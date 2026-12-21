import AVFAudio
import Foundation
import Testing
@testable import Reel2Reel

@Suite("Crossfade")
struct CrossfadeTests {
    private func fixture(rate: Double = 48000, seconds: Double = 2, channel: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2))
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: UInt32(rate * seconds)))
        buffer.frameLength = buffer.frameCapacity
        let data = try #require(buffer.floatChannelData)
        for i in 0..<Int(buffer.frameLength) {
            data[channel][i] = 0.5
            data[1 - channel][i] = 0
        }
        try file.write(from: buffer)
        return url
    }

    @Test(arguments: [0, 1, 15])
    func render(seconds: Int) async throws {
        let a = try fixture(channel: 0)
        let b = try fixture(rate: 44100, channel: 1)
        defer {
            try? FileManager.default.removeItem(at: a)
            try? FileManager.default.removeItem(at: b)
        }
        let stream = MixStream(urls: [a, a.appendingPathExtension("missing.wav"), b], index: 0)
        var frames = 0
        var handoff: Int?
        var previous = 0
        var largestPowerError: Float = 0
        while let chunk = try await stream.next(seconds: seconds) {
            let data = try #require(chunk.buffer.floatChannelData)
            for i in 0..<Int(chunk.buffer.frameLength) {
                let frame = frames + i
                // Exclude the sample-rate converter's filter edges.
                if frame > 128 && frame < (seconds == 0 ? 192000 : 144000) - 128 && abs(frame - 96000) > 128 {
                    let power = data[0][i] * data[0][i] + data[1][i] * data[1][i]
                    largestPowerError = max(largestPowerError, abs(power - (seconds == 0 ? 0.25 : 0.125)))
                }
            }
            frames += Int(chunk.buffer.frameLength)
            if chunk.position.index != previous {
                #expect(previous == 0)
                #expect(chunk.position.index == 2)
                handoff = frames
                previous = chunk.position.index
            }
        }
        #expect(abs(frames - (seconds == 0 ? 192000 : 144000)) < 128)
        #expect(abs((handoff ?? 0) - (seconds == 0 ? 96000 : 72000)) <= MixStream.block)
        #expect(largestPowerError < 0.002)
    }

    @Test @MainActor func transport() async throws {
        let a = try fixture(channel: 0)
        let b = try fixture(channel: 1)
        defer {
            try? FileManager.default.removeItem(at: a)
            try? FileManager.default.removeItem(at: b)
        }
        let first = Track(info: TagReader.read(a, modified: .now))
        let second = Track(info: TagReader.read(b, modified: .now))
        let suite = "CrossfadeTests-\(UUID())"
        let preferences = try #require(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        let player = PlayerEngine(preferences: preferences)
        defer { player.stop() }
        player.volume = 0
        #expect(player.crossfade == 0)
        player.crossfade = 1
        #expect(preferences.integer(forKey: "crossfadeSeconds") == 1)
        player.play(first, in: [first, second])
        try await Task.sleep(for: .milliseconds(1250))
        #expect(player.isPlaying)
        #expect(player.current === first)
        player.togglePlayPause()
        #expect(player.state == .paused)
        player.seek(toFraction: 0.25)
        try await Task.sleep(for: .milliseconds(150))
        #expect(abs(player.elapsed - 0.5) < 0.01)
        player.togglePlayPause()
        try await Task.sleep(for: .milliseconds(1350))
        #expect(player.current === second)
        player.seek(to: 0.25)
        player.previous()
        #expect(player.current === first)
        player.next()
        #expect(player.current === second)
        player.seek(to: 1.8)
        try await Task.sleep(for: .milliseconds(750))
        #expect(player.state == .stopped)
        #expect(player.current === second)
        #expect(player.errorMessage == nil)
    }
}
