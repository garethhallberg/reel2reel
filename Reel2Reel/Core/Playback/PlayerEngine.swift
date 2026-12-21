import AVFAudio
import Foundation
import Observation

/// The tape transport: playback state, queue, time and meter levels. Shared through the environment.
@MainActor
@Observable
final class PlayerEngine {
    enum State: Sendable { case stopped, playing, paused }

    private(set) var state: State = .stopped
    private(set) var current: Track?
    private(set) var elapsed: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var levelLeft: Double = 0
    private(set) var levelRight: Double = 0
    var errorMessage: String?
    var volume: Double = 0.8 {
        didSet { node.volume = Float(volume) }
    }
    var crossfade: Int {
        didSet { preferences.set(crossfade, forKey: "crossfadeSeconds") }
    }

    private let preferences: UserDefaults
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let node = AVAudioPlayerNode()
    @ObservationIgnored private var playback: Task<Void, Never>?
    @ObservationIgnored private var queue: [Track] = []
    @ObservationIgnored private var urls: [URL] = []
    @ObservationIgnored private var index = 0
    @ObservationIgnored private var timeStamp = Date()

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        crossfade = min(15, max(0, preferences.integer(forKey: "crossfadeSeconds")))
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: MixStream.format)
        node.volume = Float(volume)
        let sink: @Sendable (Float, Float) -> Void = { [weak self] left, right in
            Task { @MainActor in self?.receive(left: left, right: right) }
        }
        engine.mainMixerNode.installTap(onBus: 0, bufferSize: 2048, format: nil, block: Self.makeLevelTap(sink))
    }

    var isPlaying: Bool { state == .playing }

    var progress: Double {
        duration > 0 ? min(1, max(0, elapsed / duration)) : 0
    }

    /// Smooth position for drawing: extrapolates between played buffers.
    func position(at date: Date) -> TimeInterval {
        guard state == .playing else { return elapsed }
        return min(duration, elapsed + date.timeIntervalSince(timeStamp))
    }

    // MARK: Transport

    func play(_ track: Track, in list: [Track]) {
        queue = list.isEmpty ? [track] : list
        urls = queue.map(\.url)
        index = queue.firstIndex { $0.persistentModelID == track.persistentModelID } ?? 0
        start()
    }

    func togglePlayPause() {
        switch state {
        case .playing:
            node.pause()
            state = .paused
            levelLeft = 0
            levelRight = 0
        case .paused:
            node.play()
            timeStamp = .now
            state = .playing
        case .stopped:
            if current != nil { start() }
        }
    }

    func stop() {
        playback?.cancel()
        playback = nil
        node.stop()
        engine.pause()
        state = .stopped
        elapsed = 0
        levelLeft = 0
        levelRight = 0
    }

    func next() {
        guard index + 1 < queue.count else {
            stop()
            return
        }
        index += 1
        start()
    }

    /// Like a CD player: restarts the track unless you're in its first few seconds.
    func previous() {
        if elapsed > 3 || index == 0 {
            seek(to: 0)
        } else {
            index -= 1
            start()
        }
    }

    func seek(to seconds: TimeInterval) {
        guard state != .stopped, duration > 0 else { return }
        // Rebuild from the displayed side of a transition and discard both buffered tails.
        start(at: min(duration, max(0, seconds)), paused: state == .paused)
    }

    func seek(toFraction fraction: Double) {
        seek(to: duration * fraction)
    }

    func skip(by seconds: TimeInterval) {
        seek(to: elapsed + seconds)
    }

    // MARK: Internals

    private func start(at offset: Double = 0, paused: Bool = false) {
        playback?.cancel()
        node.stop()
        current = queue[index]
        duration = queue[index].duration
        elapsed = offset
        timeStamp = .now
        do {
            if !engine.isRunning { try engine.start() }
        } catch {
            errorMessage = error.localizedDescription
            stop()
            return
        }
        state = paused ? .paused : .playing
        let stream = MixStream(urls: urls, index: index, offset: offset)
        playback = Task {
            do {
                try await feed(stream)
                if !Task.isCancelled { stop() }
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
                stop()
            }
        }
    }

    /// Keep about 400 ms queued. Each run has its own completion stream, so
    /// callbacks flushed by stop/seek cannot advance the replacement queue.
    private func feed(_ stream: MixStream) async throws {
        let (played, completion) = AsyncStream<MixPosition>.makeStream()
        defer { completion.finish() }
        var iterator = played.makeAsyncIterator()
        var pending = 0
        var finished = false
        while !Task.isCancelled {
            while !finished && pending < 10 {
                guard let chunk = try await stream.next(seconds: crossfade) else {
                    finished = true
                    break
                }
                try Task.checkCancellation()
                let position = chunk.position
                node.scheduleBuffer(chunk.buffer, completionCallbackType: .dataPlayedBack) {
                    @Sendable _ in completion.yield(position)
                }
                pending += 1
            }
            guard pending > 0, !Task.isCancelled else { return }
            if isPlaying && !node.isPlaying { node.play() }
            guard let position = await iterator.next(), !Task.isCancelled else { return }
            pending -= 1
            if index != position.index {
                index = position.index
                current = queue[index]
            }
            duration = position.duration > 0 ? position.duration : queue[index].duration
            elapsed = position.elapsed
            timeStamp = .now
        }
    }

    private func receive(left: Float, right: Float) {
        guard state == .playing else {
            levelLeft = 0
            levelRight = 0
            return
        }
        levelLeft = Self.vuPosition(rms: left)
        levelRight = Self.vuPosition(rms: right)
    }

    /// Maps RMS to needle travel: 0 VU sits at -18 dBFS; the scale runs -20 VU to +3 VU.
    nonisolated static func vuPosition(rms: Float) -> Double {
        let dbfs = 20 * log10(Double(max(rms, 0.000_001)))
        let vu = dbfs + 18
        return min(1, max(0, (vu + 20) / 23))
    }

    /// Built outside the main actor so the audio thread never trips an isolation check.
    nonisolated private static func makeLevelTap(_ sink: @escaping @Sendable (Float, Float) -> Void) -> AVAudioNodeTapBlock {
        return { @Sendable buffer, _ in
            guard let channels = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            guard frames > 0 else { return }
            func rms(_ channel: Int) -> Float {
                let samples = channels[channel]
                var sum: Float = 0
                for i in 0..<frames { sum += samples[i] * samples[i] }
                return (sum / Float(frames)).squareRoot()
            }
            let left = rms(0)
            let right = buffer.format.channelCount > 1 ? rms(1) : left
            sink(left, right)
        }
    }
}
