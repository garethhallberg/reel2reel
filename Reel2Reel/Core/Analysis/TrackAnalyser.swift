import Accelerate
import Foundation

/// Measures one recording. The first pass reads all of it for length, loudness and quiet edges.
/// The second samples up to three 20-second sections for tempo and energy.
///
/// Synchronous on purpose: call it from a background actor. It checks for cancellation between
/// blocks, and what it keeps doesn't grow with the length of the recording.
enum TrackAnalyser {
    private static let blockSize = 4096

    static func measure(_ url: URL, taggedDuration: TimeInterval? = nil) throws -> TrackMeasurements {
        try Task.checkCancellation()
        return try measure(AudioFileReader(url: url), taggedDuration: taggedDuration)
    }

    static func measure(_ source: some SampleSource, taggedDuration: TimeInterval? = nil) throws -> TrackMeasurements {
        let rate = source.sampleRate, channels = source.channelCount
        guard rate >= 1_000, rate.isFinite, channels > 0 else { throw AnalysisError.unsupportedFormat }

        var block = [[Float]](repeating: [Float](repeating: 0, count: blockSize), count: channels)
        var activity = ActivityMeter(rate: rate, channels: channels)
        let canMeasureLoudness = channels <= 2 && rate >= OnsetExtractor.minimumRate
        var loudness = canMeasureLoudness ? LoudnessMeter(rate: rate, channels: channels) : nil
        var frames = 0
        var flags: Set<MeasurementIssue> = []
        while true {
            let count = try readBlock(source, &block, flags: &flags)
            guard count > 0 else { break }
            activity.process(block, count: count)
            loudness?.process(block, count: count)
            frames += count
        }
        guard frames > 0 else { throw AnalysisError.empty }

        let duration = Double(frames) / rate
        if let tagged = taggedDuration, tagged.isFinite, tagged > 0,
           abs(tagged - duration) > max(1, duration * 0.02) {
            flags.insert(.durationMismatch)
        }
        let edges = activity.edges(duration: duration)
        let rhythm = try rhythm(source, activity: activity, block: &block, flags: &flags)
        return TrackMeasurements(
            duration: duration,
            tempo: rhythm.tempo,
            energy: rhythm.energy,
            loudness: loudnessReading(loudness, channels: channels, quiet: activity.quietIssue),
            leadingQuiet: edges.leading,
            trailingQuiet: edges.trailing,
            flags: flags
        )
    }

    private static func loudnessReading(_ meter: LoudnessMeter?, channels: Int, quiet: MeasurementIssue?) -> Reading {
        if quiet == .silent { return .unknown(.silent) }
        guard let meter else { return .unknown(channels > 2 ? .unsupportedChannels : .unsupportedRate) }
        guard meter.blocks > 0 else { return .unknown(.tooShort) }
        return meter.integrated.map { Reading($0) } ?? .unknown(.tooQuiet)
    }

    private static func rhythm(_ source: some SampleSource, activity: ActivityMeter, block: inout [[Float]],
                               flags: inout Set<MeasurementIssue>) throws -> (tempo: Reading, energy: Reading) {
        if let issue = activity.quietIssue { return (.unknown(issue), .unknown(issue)) }
        let rate = source.sampleRate
        guard rate >= OnsetExtractor.minimumRate else { return (.unknown(.unsupportedRate), .unknown(.unsupportedRate)) }
        let sections = sections(in: activity.span, map: activity.map)
        guard !sections.isEmpty else { return (.unknown(.tooShort), .unknown(.tooShort)) }

        var tempos: [TempoEstimator.Estimate?] = []
        var energies: [EnergyFeatures] = []
        for section in sections {
            do {
                try source.seek(to: Int(section.lowerBound * rate))
            } catch AnalysisError.unseekable {
                return (.unknown(.unseekable), .unknown(.unseekable))
            }
            let extractor = OnsetExtractor(rate: rate, channels: source.channelCount)
            var remaining = Int((section.upperBound - section.lowerBound) * rate)
            while remaining > 0 {
                let count = min(remaining, try readBlock(source, &block, flags: &flags))
                guard count > 0 else { break }
                extractor.process(block, count: count)
                remaining -= count
            }
            guard let curves = extractor.curves() else { continue }
            tempos.append(TempoEstimator.estimate(curves))
            energies.append(EnergyFeatures(curves))
        }
        let enoughMusic = sections.count > 1 && activity.map.activeSeconds >= 16
        return (TempoEstimator.combine(tempos, enoughMusic: enoughMusic),
                EnergyScale.combine(energies, enoughMusic: enoughMusic))
    }

    /// Three 20-second sections where they fit, otherwise two or three of at least eight seconds.
    /// Each stays inside its own share of the music and slides towards the most active stretch.
    static func sections(in span: Range<Double>, map: ActivityMap) -> [Range<Double>] {
        let length = span.upperBound - span.lowerBound
        guard length >= 4, map.activeSeconds >= 4 else { return [] }
        let count = length >= 24 ? 3 : length >= 16 ? 2 : 1
        let share = length / Double(count)
        let size = min(20, share)
        return (0..<count).map { index in
            let start = span.lowerBound + Double(index) * share
            let slack = share - size
            // Prefer the very beginning, the middle and the very end.
            let preferred = count == 1 ? 0 : slack * Double(index) / Double(count - 1)
            var best = preferred
            var bestActivity = map.activity(from: start + preferred, seconds: size)
            for offset in stride(from: 0, through: slack, by: 1) {
                let active = map.activity(from: start + offset, seconds: size)
                let better = active > bestActivity + 0.02
                let closer = abs(active - bestActivity) <= 1e-9 && abs(offset - preferred) < abs(best - preferred)
                if better || closer {
                    best = offset
                    bestActivity = active
                }
            }
            return start + best..<start + best + size
        }
    }

    /// Reads a block, replacing any NaN or infinite samples with silence.
    private static func readBlock(_ source: some SampleSource, _ block: inout [[Float]],
                                  flags: inout Set<MeasurementIssue>) throws -> Int {
        try Task.checkCancellation()
        let count = try autoreleasepool { try source.read(into: &block) }
        for channel in block.indices {
            var power: Float = 0
            vDSP_svesq(block[channel], 1, &power, vDSP_Length(count))
            guard !power.isFinite else { continue }
            for i in 0..<count where !block[channel][i].isFinite || abs(block[channel][i]) > 1_000 {
                block[channel][i] = 0
                flags.insert(.invalidSamples)
            }
        }
        return count
    }
}
