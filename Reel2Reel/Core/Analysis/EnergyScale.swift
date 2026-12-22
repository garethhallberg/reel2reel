/// Combines onset density, strength and rhythmic activity into 0–100.
struct EnergyFeatures {
    /// Clear onsets per second.
    let density: Double
    /// Mean height of those onsets.
    let strength: Double
    /// Mean rise per frame, whether or not it forms a clear onset.
    let activity: Double

    init(_ curves: OnsetCurves) {
        let peaks = curves.peaks
        density = Double(peaks.count) / curves.seconds
        strength = peaks.isEmpty ? 0 : peaks.map(\.strength).reduce(0, +) / Double(peaks.count)
        activity = Double(curves.onsets.reduce(0, +)) / Double(curves.onsets.count)
    }
}

/// Version 1 bounds are the 10th and 90th percentiles of 32 garage recordings (see ROADMAP.md),
/// so 50 is a typical garage track. They are provisional until checked against tracks labelled
/// by ear. Fixed for each analysis version. Never rescaled to a listener's library or a reel.
enum EnergyScale {
    static let density = 3.5...5.3
    static let strength = 0.28...0.49
    static let activity = 0.042...0.065

    static func score(_ features: EnergyFeatures) -> Double {
        100 * (0.45 * scaled(features.density, density) + 0.35 * scaled(features.strength, strength)
            + 0.20 * scaled(features.activity, activity))
    }

    /// The median section. Confidence covers how much music was heard and whether sections agree.
    static func combine(_ sections: [EnergyFeatures], enoughMusic: Bool) -> Reading {
        guard !sections.isEmpty else { return .unknown(.tooShort) }
        let scores = sections.map(score)
        let agreement = 1 - (scores.max()! - scores.min()!) / 100
        guard enoughMusic else {
            return Reading(median(scores), confidence: min(agreement, TempoEstimator.uncertainLimit), issue: .tooShort)
        }
        return Reading(median(scores), confidence: agreement)
    }

    private static func scaled(_ value: Double, _ range: ClosedRange<Double>) -> Double {
        ramp(value, range.lowerBound, range.upperBound)
    }
}
