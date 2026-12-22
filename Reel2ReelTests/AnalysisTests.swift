import AVFAudio
import Foundation
import SFBAudioEngine
import Testing
@testable import Reel2Reel

/// Generated audio, served in blocks like a file. Each channel is the same signal with its own gain.
private final class Signal: SampleSource {
    let sampleRate: Double
    let gains: [Float]
    var samples: [Float]
    var canSeek = true
    var largestRead = 4096
    var failAfter: Int?
    private var position = 0

    var channelCount: Int { gains.count }

    init(rate: Double = 48_000, gains: [Float] = [1, 1], samples: [Float]) {
        sampleRate = rate
        self.gains = gains
        self.samples = samples
    }

    func read(into block: inout [[Float]]) throws -> Int {
        if let failAfter, position >= failAfter { throw AnalysisError.unreadable("damaged") }
        let count = min(largestRead, block[0].count, samples.count - position)
        for (channel, gain) in gains.enumerated() {
            for i in 0..<count { block[channel][i] = samples[position + i] * gain }
        }
        position += count
        return count
    }

    func seek(to frame: Int) throws {
        guard canSeek else { throw AnalysisError.unseekable }
        position = min(max(0, frame), samples.count)
    }
}

/// Small deterministic generator, so fixtures are identical on every run.
private struct Noise {
    var state: UInt32 = 1
    mutating func next() -> Float {
        state = state &* 1_664_525 &+ 1_013_904_223
        return Float(state >> 8) / Float(1 << 23) - 1
    }
}

private enum Fixture {
    static func silence(_ seconds: Double, rate: Double = 48_000) -> [Float] {
        [Float](repeating: 0, count: Int(seconds * rate))
    }

    static func tone(_ hz: Double, peak: Double, seconds: Double, rate: Double = 48_000) -> [Float] {
        (0..<Int((seconds * rate).rounded())).map { Float(peak * sin(2 * .pi * hz * Double($0) / rate)) }
    }

    static func noise(_ seconds: Double, peak: Float, rate: Double = 48_000) -> [Float] {
        var noise = Noise()
        return (0..<Int(seconds * rate)).map { _ in noise.next() * peak }
    }

    /// Short decaying noise bursts at the given times.
    static func hits(_ hits: [(time: Double, level: Float)], seconds: Double, decay: Double = 0.012,
                     rate: Double = 48_000) -> [Float] {
        var samples = silence(seconds, rate: rate)
        var noise = Noise()
        for hit in hits {
            let start = Int((hit.time * rate).rounded())
            for i in 0..<Int(decay * 5 * rate) where start + i < samples.count {
                samples[start + i] += noise.next() * hit.level * Float(exp(-Double(i) / (decay * rate)))
            }
        }
        return samples
    }

    static func clicks(_ bpm: Double, seconds: Double = 40, accents: [Float] = [0.5], rate: Double = 48_000) -> [Float] {
        let times = stride(from: 0, to: seconds, by: 60 / bpm).enumerated()
            .map { (time: $0.element, level: accents[$0.offset % accents.count]) }
        return hits(times, seconds: seconds, rate: rate)
    }

    /// Kick on one and three, snare on two and four, and even eighth notes on a bright cymbal.
    static func drums(_ bpm: Double, seconds: Double = 40, rate: Double = 48_000) -> [Float] {
        let eighth = 30 / bpm
        let times = stride(from: 0, to: seconds, by: eighth).enumerated()
        let snares = times.filter { $0.offset % 4 == 2 }.map { (time: $0.element, level: Float(0.35)) }
        let bright = hits(times.map { ($0.element, 0.35) }, seconds: seconds, rate: rate)
        let snare = hits(snares, seconds: seconds, decay: 0.03, rate: rate)
        var samples = zip(bright, snare).map(+)
        // Take out the bottom end, so only the kick is there.
        for _ in 0..<3 {
            var last: Float = 0
            for i in samples.indices {
                last += 0.12 * (samples[i] - last)
                samples[i] -= last
            }
        }
        for beat in stride(from: 0, to: seconds, by: eighth * 4) {
            let start = Int((beat * rate).rounded())
            for i in 0..<Int(0.2 * rate) where start + i < samples.count {
                let time = Double(i) / rate
                samples[start + i] += Float(0.6 * exp(-time / 0.05) * sin(2 * .pi * 70 * time))
            }
        }
        return samples
    }

    /// Lossy codecs drop the highest frequencies, which would be a real change in loudness.
    static func softened(_ samples: [Float]) -> [Float] {
        var result = samples
        for _ in 0..<4 {
            var last: Float = 0
            for i in result.indices {
                last += 0.3 * (result[i] - last)
                result[i] = last * 1.3
            }
        }
        return result
    }

    static func decibels(_ value: Double) -> Double { pow(10, value / 20) }
}

private let sure = 0.65

@Suite("Analysis: tempo")
struct TempoTests {
    @Test(arguments: [80.0, 120, 160, 190], [(44_100.0, 1), (44_100, 2), (48_000, 1), (48_000, 2)])
    func cleanClicks(bpm: Double, layout: (rate: Double, channels: Int)) throws {
        let signal = Signal(rate: layout.rate, gains: Array(repeating: 1, count: layout.channels),
                            samples: Fixture.clicks(bpm, rate: layout.rate))
        let tempo = try TrackAnalyser.measure(signal).tempo
        #expect(abs(try #require(tempo.value) - bpm) <= 2)
        #expect(tempo.confidence >= sure)
        #expect(tempo.issue == nil)
    }

    @Test(arguments: [22_050.0, 96_000])
    func otherSampleRates(rate: Double) throws {
        let tempo = try TrackAnalyser.measure(Signal(rate: rate, samples: Fixture.clicks(160, rate: rate))).tempo
        #expect(abs(try #require(tempo.value) - 160) <= 2)
        #expect(tempo.confidence >= sure)
    }

    @Test func antiPhaseStereoKeepsItsPulse() throws {
        let tempo = try TrackAnalyser.measure(Signal(gains: [1, -1], samples: Fixture.clicks(160))).tempo
        #expect(abs(try #require(tempo.value) - 160) <= 2)
        #expect(tempo.confidence >= sure)
    }

    /// Weak hits between strong ones: either reading is fair, so neither may be certain.
    @Test(arguments: [70.0, 75, 80, 95])
    func halfAndDoubleTimeIsUncertain(bpm: Double) throws {
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.clicks(bpm * 2, accents: [0.6, 0.2]))).tempo
        #expect(tempo.confidence < sure)
        #expect(tempo.issue == .ambiguousPulse)
    }

    /// Lighter eighth notes above 220 BPM can't be the beat, so they don't cast doubt on it.
    @Test(arguments: [125.0, 155])
    func fastEighthNotesLeaveTheBeatCertain(bpm: Double) throws {
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.clicks(bpm * 2, accents: [0.6, 0.2]))).tempo
        #expect(abs(try #require(tempo.value) - bpm) <= 2)
        #expect(tempo.confidence >= sure)
    }

    /// Kick and snare take turns on the beat, so even eighth notes above them aren't the beat.
    @Test(arguments: [80.0, 98, 105])
    func evenEighthNotesAreNotTheBeat(bpm: Double) throws {
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.drums(bpm))).tempo
        #expect(abs(try #require(tempo.value) - bpm) <= 2)
    }

    /// The same drums played twice as fast really are fast.
    @Test(arguments: [160.0, 185, 200])
    func fastDrumsStayFast(bpm: Double) throws {
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.drums(bpm))).tempo
        #expect(abs(try #require(tempo.value) - bpm) <= 2)
    }

    /// A kick heard in most sections outvotes one confident section at double the speed.
    @Test func mostSectionsDecideBetweenHalfAndDouble() throws {
        let slow = TempoEstimator.Estimate(bpm: 105, confidence: 0.5, ambiguous: true, halved: true)
        let fast = TempoEstimator.Estimate(bpm: 211, confidence: 0.9, ambiguous: false)
        let mostlySlow = TempoEstimator.combine([slow, slow, fast], enoughMusic: true)
        #expect(mostlySlow.value == 105)
        #expect(mostlySlow.confidence < sure)
        #expect(mostlySlow.issue == .ambiguousPulse)
        #expect(TempoEstimator.combine([slow, fast, fast], enoughMusic: true).value == 211)
    }

    /// These lie outside the search. The nearest limit and in-range multiples are both wrong.
    @Test(arguments: [40.0, 50, 58, 222, 225, 240, 300])
    func pulsesOutsideTheSearchAreNotCertain(bpm: Double) throws {
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.clicks(bpm))).tempo
        #expect(tempo.confidence < sure)
    }

    @Test func syncopationIsRightOrUncertain() throws {
        // A 3-3-2 clave over quiet quarter notes at 120 BPM.
        let beat = 0.5
        let hits = (0..<20).flatMap { bar -> [(time: Double, level: Float)] in
            let start = Double(bar) * 4 * beat
            return [0, 1.5, 3].map { (start + $0 * beat, 0.6) } + [0, 1, 2, 3].map { (start + $0 * beat, 0.25) }
        }
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.hits(hits, seconds: 40))).tempo
        #expect(tempo.confidence < sure || abs((tempo.value ?? 0) - 120) <= 2)
    }

    @Test func driftIsUncertainOrInsideItsRange() throws {
        var time = 0.0
        var hits: [(time: Double, level: Float)] = []
        while time < 60 {
            hits.append((time, 0.5))
            time += 60 / (110 + 30 * time / 60)
        }
        let tempo = try TrackAnalyser.measure(Signal(samples: Fixture.hits(hits, seconds: 60))).tempo
        #expect(tempo.confidence < sure || (110...140).contains(tempo.value ?? 0))
    }

    @Test func tempoChangeIsNotCertain() throws {
        let samples = Fixture.clicks(100, seconds: 30) + Fixture.clicks(170, seconds: 30)
        #expect(try TrackAnalyser.measure(Signal(samples: samples)).tempo.confidence < sure)
    }

    @Test func steadySoundHasNoPulse() throws {
        for samples in [Fixture.tone(440, peak: 0.3, seconds: 40), Fixture.noise(40, peak: 0.3)] {
            let tempo = try TrackAnalyser.measure(Signal(samples: samples)).tempo
            #expect(tempo.value == nil)
            #expect(tempo.issue == .unstablePulse)
        }
    }

    @Test func shortClipIsNotCertain() throws {
        let clip = try TrackAnalyser.measure(Signal(samples: Fixture.clicks(160, seconds: 10)))
        #expect(clip.tempo.confidence < sure)
        #expect(clip.energy.confidence < sure)
        #expect(clip.loudness.value != nil)
        #expect(try TrackAnalyser.measure(Signal(samples: Fixture.clicks(160, seconds: 2))).tempo == .unknown(.tooShort))
    }

    @Test func silenceAroundTheMusicIsNotSampled() throws {
        let samples = Fixture.silence(60) + Fixture.clicks(160) + Fixture.silence(60)
        let tempo = try TrackAnalyser.measure(Signal(samples: samples)).tempo
        #expect(abs(try #require(tempo.value) - 160) <= 2)
        #expect(tempo.confidence >= sure)
    }
}

@Suite("Analysis: energy")
struct EnergyTests {
    @Test func levelDoesNotChangeEnergy() throws {
        let samples = Fixture.clicks(150, accents: [0.6, 0.4, 0.5])
        let original = try TrackAnalyser.measure(Signal(samples: samples))
        let quiet = try TrackAnalyser.measure(Signal(gains: [0.5012, 0.5012], samples: samples))
        #expect(abs(try #require(original.energy.value) - (try #require(quiet.energy.value))) <= 5)
        #expect(abs(try #require(original.loudness.value) - (try #require(quiet.loudness.value)) - 6) <= 0.5)
        #expect(original.energy.confidence >= sure)
    }

    @Test func sampleRateHardlyChangesEnergy() throws {
        func energy(_ rate: Double) throws -> Double {
            let hits = stride(from: 0, to: 40, by: 0.2).enumerated().map { (time: $0.element, level: Float($0.offset % 3 + 1) * 0.02) }
            let samples = zip(Fixture.softened(Fixture.hits(hits, seconds: 40, rate: rate)),
                              Fixture.tone(300, peak: 0.1, seconds: 40, rate: rate)).map { $0 + $1 }
            return try #require(try TrackAnalyser.measure(Signal(rate: rate, samples: samples)).energy.value)
        }
        #expect(abs(try energy(44_100) - energy(48_000)) <= 3)
    }

    @Test func busyBeatsSparse() throws {
        let bed = Fixture.tone(220, peak: 0.05, seconds: 40)
        func energy(_ bpm: Double) throws -> Double {
            let samples = zip(Fixture.clicks(bpm), bed).map { $0 + $1 }
            return try #require(try TrackAnalyser.measure(Signal(samples: samples)).energy.value)
        }
        let slow = try energy(60), fast = try energy(400)
        #expect((0...100).contains(slow))
        #expect((0...100).contains(fast))
        #expect(fast > slow + 20)
    }

    @Test func steadySoundHasLittleEnergy() throws {
        for samples in [Fixture.tone(440, peak: 0.9, seconds: 40), Fixture.noise(40, peak: 0.3)] {
            let energy = try TrackAnalyser.measure(Signal(samples: samples)).energy
            #expect(try #require(energy.value) < 10)
        }
    }
}

/// Reference levels from EBU Tech 3341, the compliance cases for BS.1770 meters.
@Suite("Analysis: loudness")
struct LoudnessTests {
    private func loudness(_ parts: [(level: Double, seconds: Double)], rate: Double = 48_000,
                          gains: [Float] = [1, 1]) throws -> Double? {
        let samples = parts.flatMap {
            Fixture.tone(1000, peak: Fixture.decibels($0.level), seconds: $0.seconds, rate: rate)
        }
        return try TrackAnalyser.measure(Signal(rate: rate, gains: gains, samples: samples)).loudness.value
    }

    @Test(arguments: [44_100.0, 48_000, 96_000])
    func steadyTone(rate: Double) throws {
        #expect(abs(try #require(try loudness([(-23, 20)], rate: rate)) + 23) <= 0.1)
        #expect(abs(try #require(try loudness([(-33, 20)], rate: rate)) + 33) <= 0.1)
    }

    @Test func relativeGateDropsQuietPassages() throws {
        #expect(abs(try #require(try loudness([(-36, 10), (-23, 60), (-36, 10)])) + 23) <= 0.1)
    }

    @Test func absoluteGateDropsNearSilence() throws {
        #expect(abs(try #require(try loudness([(-72, 10), (-36, 10), (-23, 60), (-36, 10), (-72, 10)])) + 23) <= 0.1)
    }

    @Test func levelsWithinTheGateAreAveraged() throws {
        #expect(abs(try #require(try loudness([(-26, 20), (-20, 20.1), (-26, 20)])) + 23) <= 0.1)
    }

    @Test func channelsAddByPowerNotPhase() throws {
        let together = try #require(try loudness([(-23, 20)]))
        #expect(abs(together - (try #require(try loudness([(-23, 20)], gains: [1, -1])))) < 0.01)
        #expect(abs(together - (try #require(try loudness([(-23, 20)], gains: [1])))  - 3.01) < 0.05)
    }

    @Test func surroundIsReportedNotGuessed() throws {
        let result = try TrackAnalyser.measure(Signal(gains: Array(repeating: 1, count: 6),
                                                      samples: Fixture.clicks(160)))
        #expect(result.loudness == .unknown(.unsupportedChannels))
        #expect(abs(try #require(result.tempo.value) - 160) <= 2)
    }

    @Test func belowTheGateIsUnknown() throws {
        let result = try TrackAnalyser.measure(Signal(samples: Fixture.tone(1000, peak: 0.0001, seconds: 20)))
        #expect(result.loudness == .unknown(.tooQuiet))
    }
}

@Suite("Analysis: quiet edges")
struct EdgeTests {
    private func measure(_ samples: [Float], rate: Double = 48_000) throws -> TrackMeasurements {
        try TrackAnalyser.measure(Signal(rate: rate, samples: samples))
    }

    @Test(arguments: [44_100.0, 48_000])
    func digitalSilence(rate: Double) throws {
        let result = try measure(Fixture.silence(1.7, rate: rate)
            + Fixture.tone(300, peak: 0.4, seconds: 20, rate: rate) + Fixture.silence(3.3, rate: rate), rate: rate)
        #expect(abs(try #require(result.leadingQuiet.value) - 1.7) <= 0.1)
        #expect(abs(try #require(result.trailingQuiet.value) - 3.3) <= 0.1)
        #expect(result.leadingQuiet.confidence >= sure)
        #expect(result.trailingQuiet.confidence >= sure)
        #expect(abs(result.duration - 25) < 0.001)
    }

    @Test func activeEdgesAreZero() throws {
        let result = try measure(Fixture.silence(0.1) + Fixture.tone(300, peak: 0.4, seconds: 20) + Fixture.silence(0.15))
        #expect(result.leadingQuiet == Reading(0))
        #expect(result.trailingQuiet == Reading(0))
    }

    @Test func internalPausesAreNotEdges() throws {
        let tone = Fixture.tone(300, peak: 0.4, seconds: 10)
        let result = try measure(tone + Fixture.silence(8) + tone)
        #expect(result.leadingQuiet.value == 0)
        #expect(result.trailingQuiet.value == 0)
    }

    /// A single pop on a transfer isn't the start of the song.
    @Test func popsBeforeTheMusicAreUncertain() throws {
        let intro = Fixture.hits([(1, 0.4)], seconds: 3, decay: 0.002)
        let result = try measure(intro + Fixture.tone(300, peak: 0.4, seconds: 20))
        #expect(abs(try #require(result.leadingQuiet.value) - 3) <= 0.1)
        #expect(result.leadingQuiet.confidence < sure)
        #expect(result.leadingQuiet.issue == .uncertainEdge)
    }

    @Test func fadesAreUncertain() throws {
        let count = 20 * 48_000
        let samples = Fixture.tone(300, peak: 0.4, seconds: 20).enumerated().map { index, sample in
            sample * min(1, Float(count - index) / Float(6 * 48_000))
        }
        let result = try measure(samples + Fixture.silence(2))
        #expect(abs(try #require(result.trailingQuiet.value) - 2) <= 0.3)
        #expect(result.trailingQuiet.confidence < sure)
        #expect(result.leadingQuiet.confidence >= sure)
    }

    /// Tape hiss just over the threshold isn't clearly music.
    @Test func noisyLeadInIsUncertain() throws {
        let result = try measure(Fixture.noise(3, peak: 0.005) + Fixture.tone(300, peak: 0.5, seconds: 20))
        #expect(result.leadingQuiet.confidence < sure)
    }

    @Test func constantOffsetIsStillQuiet() throws {
        let samples = Fixture.silence(2) + Fixture.tone(300, peak: 0.4, seconds: 20)
        let result = try measure(samples.map { $0 + 0.01 })
        #expect(abs(try #require(result.leadingQuiet.value) - 2) <= 0.1)
    }

    @Test func silenceIsNotCountedTwice() throws {
        let result = try measure(Fixture.silence(20))
        for reading in [result.tempo, result.energy, result.loudness, result.leadingQuiet, result.trailingQuiet] {
            #expect(reading == .unknown(.silent))
        }
        #expect(result.duration == 20)
    }

    @Test func oneSidedSilenceUsesTheLoudestChannel() throws {
        let result = try TrackAnalyser.measure(Signal(gains: [0, 1], samples: Fixture.tone(300, peak: 0.4, seconds: 20)))
        #expect(result.leadingQuiet.value == 0)
    }
}

@Suite("Analysis: reading")
struct AnalysisReadingTests {
    @Test func blockSizeDoesNotMatter() throws {
        let samples = Fixture.silence(1) + Fixture.clicks(140) + Fixture.silence(1)
        let whole = try TrackAnalyser.measure(Signal(samples: samples))
        let uneven = Signal(samples: samples)
        uneven.largestRead = 317
        let pieces = try TrackAnalyser.measure(uneven)
        #expect(abs(try #require(whole.tempo.value) - (try #require(pieces.tempo.value))) < 0.1)
        #expect(abs(try #require(whole.energy.value) - (try #require(pieces.energy.value))) < 0.1)
        #expect(abs(try #require(whole.loudness.value) - (try #require(pieces.loudness.value))) < 0.01)
        #expect(whole.leadingQuiet == pieces.leadingQuiet)
        #expect(whole.trailingQuiet == pieces.trailingQuiet)
        #expect(whole.duration == pieces.duration)
    }

    @Test func invalidSamplesAreFlaggedAndResultsStayFinite() throws {
        let signal = Signal(samples: Fixture.clicks(160))
        signal.samples[100_000] = .nan
        signal.samples[200_000] = .infinity
        let result = try TrackAnalyser.measure(signal)
        #expect(result.flags.contains(.invalidSamples))
        for reading in [result.tempo, result.energy, result.loudness, result.leadingQuiet, result.trailingQuiet] {
            #expect(try #require(reading.value).isFinite)
        }
    }

    @Test func unseekableRecordingsKeepWhatWasMeasured() throws {
        let signal = Signal(samples: Fixture.clicks(160))
        signal.canSeek = false
        let result = try TrackAnalyser.measure(signal)
        #expect(result.tempo == .unknown(.unseekable))
        #expect(result.energy == .unknown(.unseekable))
        #expect(result.loudness.value != nil)
    }

    @Test func damagedAndEmptyRecordingsThrow() {
        let damaged = Signal(samples: Fixture.clicks(160))
        damaged.failAfter = 500_000
        #expect(throws: AnalysisError.unreadable("damaged")) { try TrackAnalyser.measure(damaged) }
        #expect(throws: AnalysisError.empty) { try TrackAnalyser.measure(Signal(samples: [])) }
    }

    @Test func taggedLengthIsCheckedNotTrusted() throws {
        let signal = Signal(samples: Fixture.tone(300, peak: 0.4, seconds: 20))
        #expect(try TrackAnalyser.measure(signal, taggedDuration: 20.2).flags.isEmpty)
        try signal.seek(to: 0)
        let result = try TrackAnalyser.measure(signal, taggedDuration: 35)
        #expect(result.flags == [.durationMismatch])
        #expect(result.duration == 20)
    }

    @Test func cancellationStopsTheRead() async {
        let task = Task.detached {
            withUnsafeCurrentTask { $0?.cancel() }
            return try TrackAnalyser.measure(Signal(samples: Fixture.clicks(160)))
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}

@Suite("Analysis: files")
struct AnalysisFileTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Analysis-\(UUID())")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func write(_ samples: [Float], to url: URL, rate: Double = 48_000, channels: UInt32 = 2,
                       settings: [String: Any]? = nil) throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels))
        let file = try AVAudioFile(forWriting: url, settings: settings ?? [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        ])
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: UInt32(samples.count)))
        buffer.frameLength = buffer.frameCapacity
        for channel in 0..<Int(channels) {
            for i in samples.indices { buffer.floatChannelData![channel][i] = samples[i] }
        }
        try file.write(from: buffer)
    }

    @Test(arguments: ["wav", "aiff", "m4a", "mp3", "ogg", "opus", "flac"])
    func everyPlaybackFormat(ext: String) throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let samples = Fixture.silence(1.5) + Fixture.softened(Fixture.clicks(160, seconds: 30)) + Fixture.silence(2)
        let wav = folder.appendingPathComponent("source.wav")
        try write(samples, to: wav)
        let url = folder.appendingPathComponent("test.\(ext)")
        if ext == "m4a" {
            try write(samples, to: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2,
            ])
        } else {
            try AudioConverter.convert(wav, to: url)
        }
        let before = try Data(contentsOf: url)

        let expected = try TrackAnalyser.measure(Signal(samples: samples))
        let result = try TrackAnalyser.measure(url)
        #expect(abs(result.duration - 33.5) < 0.1)
        #expect(abs(try #require(result.tempo.value) - 160) <= 2)
        #expect(result.tempo.confidence >= sure)
        #expect(abs(try #require(result.loudness.value) - (try #require(expected.loudness.value))) <= 0.5)
        #expect(abs(try #require(result.leadingQuiet.value) - 1.5) <= 0.1)
        // The last click is 0.25 s before the end of the click track.
        #expect(abs(try #require(result.trailingQuiet.value) - (try #require(expected.trailingQuiet.value))) <= 0.1)
        #expect(try Data(contentsOf: url) == before)
    }

    @Test func monoFileAt44100() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("mono.wav")
        try write(Fixture.tone(1000, peak: Fixture.decibels(-20), seconds: 20, rate: 44_100), to: url,
                  rate: 44_100, channels: 1)
        let reader = try AudioFileReader(url: url)
        #expect(reader.sampleRate == 44_100)
        #expect(reader.channelCount == 1)
        #expect(abs(try #require(try TrackAnalyser.measure(reader).loudness.value) + 23.01) <= 0.1)
    }

    @Test func seekLandsOnTheFrame() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("ramp.wav")
        try write((0..<48_000).map { Float($0) / 48_000 }, to: url)
        let reader = try AudioFileReader(url: url)
        var block = [[Float]](repeating: [Float](repeating: 0, count: 100), count: 2)
        try reader.seek(to: 24_000)
        #expect(try reader.read(into: &block) == 100)
        #expect(abs(block[1][0] - 0.5) < 0.001)
        #expect(block[0].count == 100)
    }

    @Test func missingAndCorruptFilesThrow() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: AnalysisError.self) { try TrackAnalyser.measure(folder.appendingPathComponent("gone.mp3")) }
        let corrupt = folder.appendingPathComponent("corrupt.flac")
        try Data(repeating: 0x5A, count: 40_000).write(to: corrupt)
        #expect(throws: AnalysisError.self) { try TrackAnalyser.measure(corrupt) }
    }
}
