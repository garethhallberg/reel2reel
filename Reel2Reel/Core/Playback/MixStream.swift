import AVFAudio
import Foundation
import SFBAudioEngine

struct MixPosition: Sendable {
    let index: Int
    let elapsed: TimeInterval
    let duration: TimeInterval
}

/// Decode and mix ahead of playback. Only finished buffers leave this actor.
actor MixStream {
    static let rate = 48_000.0
    static let block = 2048
    static var format: AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
    }

    private let urls: [URL]
    private var cursor: Int
    private var offset: Double
    private var active: Source?
    private var cued: Source?
    private var overlap = 0
    private var mixed = 0
    private var headroom: Float?

    init(urls: [URL], index: Int, offset: Double = 0) {
        self.urls = urls
        cursor = index
        self.offset = offset
    }

    // Skip unavailable files without interrupting the outgoing track.
    private func load() throws -> Source? {
        while cursor < urls.count {
            try Task.checkCancellation()
            let index = cursor
            cursor += 1
            let start = offset
            offset = 0
            do {
                let source = try Source(url: urls[index], index: index, offset: start)
                if try source.refill() { return source }
            } catch {
                if cursor == urls.count && active == nil { throw error }
            }
        }
        return nil
    }

    /// Never spend more than half of either song in one transition.
    static func fadeFrames(seconds: Int, outgoing: Int, incoming: Int, remaining: Int) -> Int {
        guard outgoing > 0, incoming > 0 else { return 0 }
        return max(0, min(seconds * Int(rate), outgoing / 2, incoming / 2, remaining))
    }

    struct Chunk {
        let buffer: AVAudioPCMBuffer
        let position: MixPosition
    }

    func next(seconds: Int) throws -> sending Chunk? {
        if active == nil { active = try load() }
        while let a = active {
            try Task.checkCancellation()
            guard try a.refill() else {
                active = cued
                cued = nil
                overlap = 0
                mixed = 0
                if active == nil { active = try load() }
                continue
            }

            let remaining = a.length - a.frame
            if cued == nil && cursor < urls.count &&
                (a.length <= 0 || remaining <= (seconds + 2) * Int(Self.rate)) {
                cued = try load()
            }

            var count = a.available
            if let b = cued, overlap == 0 {
                let fade = Self.fadeFrames(seconds: seconds, outgoing: a.length,
                                           incoming: b.length, remaining: remaining)
                if fade > 0 {
                    if remaining > fade { count = min(count, remaining - fade) }
                    else { overlap = fade }
                }
            }

            var incoming: Source?
            if overlap > 0, let b = cued {
                if try b.refill() {
                    incoming = b
                    count = min(count, b.available, overlap - mixed)
                } else {
                    cued = nil
                    overlap = 0
                    mixed = 0
                }
            }

            let output = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: AVAudioFrameCount(count))!
            output.frameLength = output.frameCapacity
            // Reserve 3 dB for correlated peaks. Ramp changes to avoid a step when turning the dial.
            let target: Float = seconds > 0 || overlap > 0 ? 1 / sqrt(2) : 1
            let start = headroom ?? target
            let dest = output.floatChannelData!
            let left = a.samples
            let right = incoming?.samples
            for i in 0..<count {
                let gain = start + (target - start) * Float(i + 1) / Float(count)
                let angle = overlap > 0 ? Float(mixed + i) / Float(overlap) * .pi / 2 : 0
                let outGain = cos(angle) * gain
                let inGain = sin(angle) * gain
                for channel in 0..<2 {
                    var sample = left[channel][a.readIndex + i] * outGain
                    if let right, let incoming {
                        sample += right[channel][incoming.readIndex + i] * inGain
                    }
                    dest[channel][i] = sample
                }
            }
            headroom = target
            a.advance(count)
            incoming?.advance(count)
            if incoming != nil { mixed += count }
            let displayed = (mixed * 2 >= overlap ? incoming : nil) ?? a
            if mixed == overlap && overlap > 0 {
                active = cued
                cued = nil
                overlap = 0
                mixed = 0
            }
            return Chunk(buffer: output, position: displayed.position)
        }
        return nil
    }
}

/// One decoder, two bounded scratch buffers. The converter calls its input block
/// synchronously on the decoding worker, never on the audio render thread.
private final class Source {
    private let index: Int
    private let input: DecoderInput
    private let converter: AVAudioConverter
    private let buffer: AVAudioPCMBuffer
    let length: Int
    private(set) var frame: Int
    private(set) var readIndex = 0
    var available: Int { Int(buffer.frameLength) - readIndex }
    var samples: UnsafePointer<UnsafeMutablePointer<Float>> { buffer.floatChannelData! }
    var position: MixPosition {
        MixPosition(index: index, elapsed: Double(frame) / MixStream.rate,
                    duration: Double(max(0, length)) / MixStream.rate)
    }

    init(url: URL, index: Int, offset: Double) throws {
        self.index = index
        input = try DecoderInput(url: url)
        let decoder = input.decoder
        let format = decoder.processingFormat
        let rate = format.sampleRate
        guard let converter = AVAudioConverter(from: format, to: MixStream.format),
              let buffer = AVAudioPCMBuffer(pcmFormat: MixStream.format,
                                            frameCapacity: AVAudioFrameCount(MixStream.block)) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.converter = converter
        self.buffer = buffer
        if format.channelCount == 1 { converter.channelMap = [0, 0] }
        length = Int((Double(decoder.length) * MixStream.rate / rate).rounded())
        let start = max(0, min(Int64(offset * rate), decoder.length - 1))
        if start > 0 { try decoder.seek(to: start) }
        frame = Int(Double(start) * MixStream.rate / rate)
    }

    func advance(_ count: Int) {
        frame += count
        readIndex += count
    }

    func refill() throws -> Bool {
        guard available == 0 else { return true }
        readIndex = 0
        buffer.frameLength = 0
        var error: NSError?
        let status = converter.convert(to: buffer, error: &error) { [input] requested, status in
            input.read(requested, status: status)
        }
        if let failure = input.failure { throw failure }
        if let error { throw error }
        return status != .error && available > 0
    }
}

// Confined to Source.refill. AVAudioConverter imports its synchronous callback as @Sendable.
private final class DecoderInput: @unchecked Sendable {
    let decoder: AudioDecoder
    private let buffer: AVAudioPCMBuffer
    private(set) var failure: Error?

    init(url: URL) throws {
        decoder = try AudioDecoder(url: url)
        try decoder.open()
        guard let buffer = AVAudioPCMBuffer(pcmFormat: decoder.processingFormat, frameCapacity: 8192)
        else { throw CocoaError(.fileReadCorruptFile) }
        self.buffer = buffer
    }

    func read(_ count: AVAudioPacketCount, status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
        do {
            try decoder.decode(into: buffer, length: min(count, buffer.frameCapacity))
            guard buffer.frameLength > 0 else {
                status.pointee = .endOfStream
                return nil
            }
            status.pointee = .haveData
            return buffer
        } catch {
            failure = error
            status.pointee = .noDataNow
            return nil
        }
    }
}
