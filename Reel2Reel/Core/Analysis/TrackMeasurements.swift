import Foundation

/// Why a measurement is missing or doubtful.
enum MeasurementIssue: String, Codable, Sendable, CaseIterable {
    case silent, tooQuiet, tooShort, unstablePulse, ambiguousPulse
    case unsupportedChannels, unsupportedRate, uncertainEdge, unseekable
    case durationMismatch, invalidSamples

    var explanation: String {
        switch self {
        case .silent: "The recording is silent."
        case .tooQuiet: "The recording is too quiet to measure."
        case .tooShort: "There isn't enough music to measure."
        case .unstablePulse: "No steady pulse was found."
        case .ambiguousPulse: "The pulse could be read at more than one speed."
        case .unsupportedChannels: "Loudness is only measured for mono and stereo."
        case .unsupportedRate: "The sample rate is too low to measure."
        case .uncertainEdge: "The recording fades or is noisy at this edge."
        case .unseekable: "The file can't be sampled part way through."
        case .durationMismatch: "The decoded length differs from the tagged length."
        case .invalidSamples: "The file contains invalid audio samples."
        }
    }
}

/// One result. An unknown value always carries a reason. Confidence is an internal
/// reliability score from 0 to 1, not a calibrated probability.
struct Reading: Codable, Sendable, Equatable {
    let value: Double?
    let confidence: Double
    let issue: MeasurementIssue?

    init(_ value: Double, confidence: Double = 1, issue: MeasurementIssue? = nil) {
        self.value = value
        self.confidence = confidence
        self.issue = issue
    }

    private init(issue: MeasurementIssue) {
        value = nil
        confidence = 0
        self.issue = issue
    }

    static func unknown(_ issue: MeasurementIssue) -> Reading { Reading(issue: issue) }
}

/// Everything measured from one recording. Plain values, safe to pass between actors.
struct TrackMeasurements: Codable, Sendable, Equatable {
    /// Raise this whenever any detector parameter, mapping or calibration constant changes.
    static let currentVersion = 1

    var version = currentVersion
    /// Decoded length in seconds.
    var duration: TimeInterval
    /// Beats per minute.
    var tempo: Reading
    /// Relative intensity, 0–100, independent of level.
    var energy: Reading
    /// Integrated loudness in LUFS.
    var loudness: Reading
    /// Seconds of quiet before the first and after the last sustained sound.
    var leadingQuiet: Reading
    var trailingQuiet: Reading
    /// Problems with the file as a whole.
    var flags: Set<MeasurementIssue> = []
}
