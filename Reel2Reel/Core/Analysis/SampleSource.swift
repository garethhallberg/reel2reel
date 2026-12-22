import Foundation

/// A stream of float samples at the recording's own rate, one array per channel.
protocol SampleSource: AnyObject {
    var sampleRate: Double { get }
    var channelCount: Int { get }

    /// Overwrites the start of each channel's array, never growing it.
    /// Returns the number of frames written. Zero means the end.
    func read(into block: inout [[Float]]) throws -> Int
    func seek(to frame: Int) throws
}

enum AnalysisError: LocalizedError, Equatable {
    case unreadable(String)
    case unsupportedFormat
    case unseekable
    case empty
    /// The file can't be reached, perhaps because its drive is disconnected.
    case unavailable
    /// The file changed each time it was read.
    case changing
    /// The file couldn't be read last time and hasn't changed since. Holds that explanation.
    case failedBefore(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason): "Couldn't read the recording: \(reason)"
        case .unsupportedFormat: "This audio format or channel layout isn't supported."
        case .unseekable: "This file can't be read from part way through."
        case .empty: "The file contains no audio."
        case .unavailable: "The file can't be reached. Check that its drive is connected."
        case .changing: "The file is still changing. Try again when it has finished copying."
        case .failedBefore(let reason): reason
        }
    }
}
