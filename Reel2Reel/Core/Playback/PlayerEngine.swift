import AVFAudio
import Foundation
import Observation
import SFBAudioEngine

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
        didSet { try? player.setVolume(Float(volume)) }
    }

    @ObservationIgnored private let player = AudioPlayer()
    @ObservationIgnored private var events: PlayerEvents?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var queue: [Track] = []
    @ObservationIgnored private var index = 0
    @ObservationIgnored private var stopRequested = false
    @ObservationIgnored private var timeStamp = Date()

    init() {
        // The engine lives as long as the app, so strong captures here are deliberate.
        let events = PlayerEvents(
            onEnd: { Task { @MainActor in self.trackFinished() } },
            onError: { message in Task { @MainActor in self.errorMessage = message } }
        )
        self.events = events
        player.delegate = events

        let sink: @Sendable (Float, Float) -> Void = { left, right in
            Task { @MainActor in self.receive(left: left, right: right) }
        }
        player.mainMixerNode.installTap(onBus: 0, bufferSize: 2048, format: nil, block: Self.makeLevelTap(sink))
        try? player.setVolume(Float(volume))
    }

    var isPlaying: Bool { state == .playing }

    var progress: Double {
        duration > 0 ? min(1, max(0, elapsed / duration)) : 0
    }

    /// Smooth position for drawing: extrapolates between the 4 Hz time updates.
    func position(at date: Date) -> TimeInterval {
        guard state == .playing else { return elapsed }
        return min(duration, elapsed + date.timeIntervalSince(timeStamp))
    }

    // MARK: Transport

    func play(_ track: Track, in list: [Track]) {
        queue = list.isEmpty ? [track] : list
        index = queue.firstIndex { $0.persistentModelID == track.persistentModelID } ?? 0
        start(queue[index])
    }

    func togglePlayPause() {
        switch state {
        case .playing:
            player.pause()
            syncTime()
            state = .paused
        case .paused:
            do {
                try player.play()
                timeStamp = .now
                state = .playing
            } catch {
                errorMessage = error.localizedDescription
            }
        case .stopped:
            if let current { start(current) }
        }
    }

    func stop() {
        guard state != .stopped else { return }
        stopRequested = true
        player.stop()
        state = .stopped
        elapsed = 0
        levelLeft = 0
        levelRight = 0
        ticker?.cancel()
    }

    func next() {
        guard index + 1 < queue.count else {
            stop()
            return
        }
        index += 1
        start(queue[index])
    }

    /// Like a CD player: restarts the track unless you're in its first few seconds.
    func previous() {
        if elapsed > 3 || index == 0 {
            seek(to: 0)
        } else {
            index -= 1
            start(queue[index])
        }
    }

    func seek(to seconds: TimeInterval) {
        guard state != .stopped else { return }
        _ = player.seek(time: max(0, seconds))
        syncTime()
    }

    func seek(toFraction fraction: Double) {
        guard state != .stopped else { return }
        let target = min(1, max(0, fraction))
        guard player.seek(position: target) else { return }
        // The decoder applies seeks asynchronously. While paused there's no ticker to refresh the display.
        elapsed = target * duration
        timeStamp = .now
    }

    func skip(by seconds: TimeInterval) {
        seek(to: elapsed + seconds)
    }

    // MARK: Internals

    private func start(_ track: Track) {
        do {
            stopRequested = false
            try player.play(track.url)
            current = track
            duration = track.duration
            elapsed = 0
            timeStamp = .now
            state = .playing
            startTicker()
        } catch {
            errorMessage = "Couldn't play “\(track.title)”: \(error.localizedDescription)"
            state = .stopped
        }
    }

    private func trackFinished() {
        if stopRequested {
            stopRequested = false
            return
        }
        next()
    }

    private func syncTime() {
        if let time = player.currentTime { elapsed = time }
        if let total = player.totalTime, total > 0 { duration = total }
        timeStamp = .now
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.state == .playing { self.syncTime() }
                try? await Task.sleep(for: .milliseconds(250))
            }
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

/// SFBAudioEngine calls its delegate on its own threads; this forwards just the events we need.
final class PlayerEvents: NSObject, AudioPlayer.Delegate, @unchecked Sendable {
    private let onEnd: @Sendable () -> Void
    private let onError: @Sendable (String) -> Void

    init(onEnd: @escaping @Sendable () -> Void, onError: @escaping @Sendable (String) -> Void) {
        self.onEnd = onEnd
        self.onError = onError
    }

    func audioPlayerEndOfAudio(_ audioPlayer: AudioPlayer) {
        onEnd()
    }

    func audioPlayer(_ audioPlayer: AudioPlayer, encounteredError error: any Error) {
        onError(error.localizedDescription)
    }
}
