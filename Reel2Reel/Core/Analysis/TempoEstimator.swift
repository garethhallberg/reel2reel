import Accelerate

/// Finds the pulse in onset curves by autocorrelation, and says how far to trust it.
///
/// 1. Score each beat period from 60 to 220 BPM by the mean correlation at up to six multiples.
/// 2. Take the shortest period that is a peak and scores within 85% of the best. An evenly
///    struck pulse scores the same at double and triple its period.
/// 3. Look for a rival at two or three times the period, or half or a third. Strong and weak
///    hits taking turns could be read either way, so confidence drops.
/// 4. Check a fast reading against the kick. Kick and snare take turns on the beat, so a kick that
///    returns every four pulses but not every two means the pulse is eighth notes. Halve it.
/// 5. Combine sections. High confidence needs two that are credible and agree within 4%.
enum TempoEstimator {
    static let range = 60.0...220.0
    static let credible = 0.5
    /// The most a single section or a short recording can score. Below the 0.65 that reels ask for.
    static let uncertainLimit = 0.4

    /// Noise rarely correlates this well, and never consistently between sections.
    static let weakestPulse = 0.08

    /// From here up, a pulse could be the eighth notes of a song at half the speed.
    static let fastest = 140.0

    struct Estimate {
        let bpm: Double
        let confidence: Double
        let ambiguous: Bool
        /// The kick showed the pulse was eighth notes, so this is half of it.
        var halved = false
    }

    static func combine(_ sections: [Estimate?], enoughMusic: Bool) -> Reading {
        let found = sections.compactMap { $0 }
        guard var best = found.max(by: { $0.confidence < $1.confidence }) else { return .unknown(.unstablePulse) }
        // Sections an octave apart hear the same pulse. If most of them found the kick at half speed, believe it.
        let slow = found.filter { $0.halved && abs($0.bpm * 2 / best.bpm - 1) <= 0.04 }
        let fast = found.filter { abs($0.bpm / best.bpm - 1) <= 0.04 }
        if slow.count > fast.count, let slowest = slow.max(by: { $0.confidence < $1.confidence }) { best = slowest }
        let agreeing = found.filter { abs($0.bpm / best.bpm - 1) <= 0.04 }
        let bpm = median(agreeing.map(\.bpm))
        // Sections that found nothing count against the result, at half weight.
        let share = Double(agreeing.count) / (Double(found.count) + Double(sections.count - found.count) / 2)
        var confidence = agreeing.map(\.confidence).reduce(0, +) / Double(agreeing.count) * share
        guard enoughMusic else {
            return Reading(bpm, confidence: min(confidence, uncertainLimit), issue: .tooShort)
        }
        if agreeing.filter({ $0.confidence >= credible }).count < 2 { confidence = min(confidence, uncertainLimit) }
        guard confidence < credible else { return Reading(bpm, confidence: confidence) }
        return Reading(bpm, confidence: confidence, issue: best.ambiguous ? .ambiguousPulse : .unstablePulse)
    }

    static func estimate(_ curves: OnsetCurves) -> Estimate? {
        // Steady sound has no onsets. Normalising its ripple could invent a pulse.
        guard Double(curves.peaks.count) >= curves.seconds / 4,
              let pulse = Correlation(curves.onsets), let accents = Correlation(curves.accents) else { return nil }

        // Search a little past the top, so a faster pulse isn't mistaken for one at the limit.
        let shortest = 60 / 260 * OnsetExtractor.framesPerSecond
        let longest = 60 / range.lowerBound * OnsetExtractor.framesPerSecond
        let step = 0.05
        let periods = Array(stride(from: shortest - 1, through: longest + 1, by: step))
        let scores = periods.map { pulse.support($0, multiples: 1...6) }
        let peaks = (1..<periods.count - 1).filter { scores[$0] > scores[$0 - 1] && scores[$0] >= scores[$0 + 1] }
        guard let best = peaks.map({ scores[$0] }).max(), best > 0,
              let choice = peaks.first(where: { scores[$0] >= 0.85 * best }),
              scores[choice] >= weakestPulse else { return nil }
        // Too fast to be the beat, so judge half of it. Step 3 rejects it if the hits are all equal.
        let period = periods[choice] < 60 / range.upperBound * OnsetExtractor.framesPerSecond
            ? periods[choice] * 2 : periods[choice]
        let bpm = 60 * OnsetExtractor.framesPerSecond / period
        guard range.contains(bpm) else { return nil }

        // Do the beats between every second or third one hold up? 1 means they are equal.
        let slower = [2, 3].map { accents.evenness(period, group: $0) }.min()!
        // Is something as strong happening between the beats?
        let faster = [2, 3].map { factor -> Double in
            let division = period / Double(factor)
            // Too fast to be the beat, so ordinary eighth notes, unless they are struck as hard.
            return bpm * Double(factor) > range.upperBound
                ? ramp(accents.evenness(division, group: factor), 0.85, 0.95)
                : ramp(pulse.evenness(division, group: factor), 0.35, 0.7)
        }.max()!
        let clarity = ramp(slower, 0.65, 0.9) * (1 - faster)
        let strength = ramp(scores[choice], 0.05, 0.35)
        guard bpm >= fastest, let kick = Correlation(curves.kicks)?.kickEveryOtherBeat(period) else {
            return Estimate(bpm: bpm, confidence: strength * clarity, ambiguous: clarity < 0.75)
        }
        if kick < 0.7 {
            let clarity = 1 - ramp(kick, 0.5, 0.8)
            return Estimate(bpm: bpm / 2, confidence: strength * clarity, ambiguous: clarity < 0.75, halved: true)
        }
        let settled = clarity * ramp(kick, 0.7, 0.85)
        return Estimate(bpm: bpm, confidence: strength * settled, ambiguous: settled < 0.75)
    }
}

/// Normalised autocorrelation of an onset curve, up to six seconds.
private struct Correlation {
    private let values: [Double]

    init?(_ curve: [Float]) {
        let base = OnsetCurves.movingMean(curve, radius: 50)
        // A short triangular blur absorbs players' timing and frame rounding.
        let raised = zip(curve, base).map { max(0, $0 - $1) }
        let blurred = OnsetCurves.movingMean(OnsetCurves.movingMean(raised, radius: 1), radius: 1)
        let mean = vDSP.mean(blurred)
        let centred = blurred.map { $0 - mean }
        let count = centred.count
        let limit = min(620, count * 3 / 5)
        guard limit > 110 else { return nil }
        let power = vDSP.sumOfSquares(centred) / Float(count)
        guard power > 0, power.isFinite else { return nil }
        values = centred.withUnsafeBufferPointer { data in
            (0...limit).map { lag in
                var sum: Float = 0
                vDSP_dotpr(data.baseAddress!, 1, data.baseAddress! + lag, 1, &sum, vDSP_Length(count - lag))
                return Double(sum / Float(count - lag) / power)
            }
        }
    }

    private subscript(lag: Double) -> Double? {
        let low = Int(lag)
        guard low + 1 < values.count else { return nil }
        let part = lag - Double(low)
        return values[low] * (1 - part) + values[low + 1] * part
    }

    func support(_ period: Double, multiples: some Sequence<Int>) -> Double {
        let found = multiples.compactMap { self[Double($0) * period] }
        return found.isEmpty ? 0 : found.reduce(0, +) / Double(found.count)
    }

    /// How well the kick repeats every two beats, relative to every four or eight. Near 1 when the
    /// period is the beat, and near 0 when it's half a beat. Nil without a clear kick.
    func kickEveryOtherBeat(_ period: Double) -> Double? {
        guard let two = self[2 * period], let four = self[4 * period] else { return nil }
        let whole = max(four, self[8 * period] ?? four)
        return whole >= 0.2 ? max(0, two) / whole : nil
    }

    /// Support at multiples that don't complete a group, relative to those that do.
    func evenness(_ period: Double, group: Int) -> Double {
        let whole = support(period, multiples: (1...2).map { $0 * group })
        guard whole > 0 else { return 1 }
        return max(0, support(period, multiples: (1..<2 * group).filter { !$0.isMultiple(of: group) }) / whole)
    }
}
