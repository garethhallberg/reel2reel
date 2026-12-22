import AVFAudio
import Foundation
import SFBAudioEngine

/// Reads one file with its own decoder, separate from playback. Holds two small buffers at most.
/// Synchronous on purpose: call it from a background actor.
final class AudioFileReader: SampleSource {
    private static let capacity: AVAudioFrameCount = 4096

    let sampleRate: Double
    let channelCount: Int
    private let decoder: AudioDecoder
    private let decoded: AVAudioPCMBuffer
    private let floats: AVAudioPCMBuffer
    /// Only needed when the decoder doesn't already produce separate float channels.
    private let converter: AVAudioConverter?

    init(url: URL) throws {
        do {
            decoder = try AudioDecoder(url: url)
            try decoder.open()
        } catch {
            throw AnalysisError.unreadable(error.localizedDescription)
        }
        let source = decoder.processingFormat
        guard source.sampleRate > 0, source.channelCount > 0,
              let decoded = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: Self.capacity) else {
            throw AnalysisError.unsupportedFormat
        }
        sampleRate = source.sampleRate
        channelCount = Int(source.channelCount)
        self.decoded = decoded

        if source.commonFormat == .pcmFormatFloat32 && !source.isInterleaved {
            floats = decoded
            converter = nil
        } else {
            // Same rate and channels, so conversion never mixes channels or shifts time.
            let target = source.channelLayout.map {
                AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: source.sampleRate,
                              interleaved: false, channelLayout: $0)
            } ?? AVAudioFormat(standardFormatWithSampleRate: source.sampleRate, channels: source.channelCount)
            guard let target, let converter = AVAudioConverter(from: source, to: target),
                  let floats = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: Self.capacity) else {
                throw AnalysisError.unsupportedFormat
            }
            self.floats = floats
            self.converter = converter
        }
    }

    func read(into block: inout [[Float]]) throws -> Int {
        let wanted = min(Int(Self.capacity), block[0].count)
        do {
            try decoder.decode(into: decoded, length: AVAudioFrameCount(wanted))
            guard decoded.frameLength > 0 else { return 0 }
            try converter?.convert(to: floats, from: decoded)
        } catch {
            throw AnalysisError.unreadable(error.localizedDescription)
        }
        guard let data = floats.floatChannelData else { throw AnalysisError.unsupportedFormat }
        let count = min(wanted, Int(floats.frameLength))
        for channel in 0..<channelCount {
            block[channel].withUnsafeMutableBufferPointer {
                $0.baseAddress!.update(from: data[channel], count: count)
            }
        }
        return count
    }

    func seek(to frame: Int) throws {
        guard decoder.supportsSeeking else { throw AnalysisError.unseekable }
        do {
            try decoder.seek(to: AVAudioFramePosition(frame))
        } catch {
            throw AnalysisError.unseekable
        }
    }
}
