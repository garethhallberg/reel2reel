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

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason): "Couldn't read the recording: \(reason)"
        case .unsupportedFormat: "This audio format or channel layout isn't supported."
        case .unseekable: "This file can't be read from part way through."
        case .empty: "The file contains no audio."
        }
    }
}
