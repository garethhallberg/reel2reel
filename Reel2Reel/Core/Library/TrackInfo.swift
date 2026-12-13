import Foundation

/// Plain, Sendable tag data read from a file. Crosses actor boundaries; `Track` doesn't.
struct TrackInfo: Sendable, Equatable {
    var path: String
    var title: String
    var artist: String
    var album: String
    var albumArtist: String?
    var trackNumber: Int?
    var discNumber: Int?
    var year: Int?
    var genre: String?
    var duration: TimeInterval
    var format: String
    var fileModified: Date
}

/// Pure clean-up rules for messy tags. Unit tested.
enum TagNormaliser {
    static let unknownArtist = "Unknown Artist"
    static let unknownAlbum = "Unknown Album"

    /// Trims whitespace and control characters; empty becomes `nil`.
    static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value
            .replacingOccurrences(of: "\u{0}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// "03 - So What.mp3" → "So What", "my_great_song.ogg" → "my great song".
    static func titleFromFilename(_ url: URL) -> String {
        var name = url.deletingPathExtension().lastPathComponent
        name = name.replacingOccurrences(of: "_", with: " ")
        if let range = name.range(of: #"^\s*\d{1,3}(\s*[-.)]\s*|\s+)"#, options: .regularExpression),
           range.upperBound < name.endIndex {
            name.removeSubrange(range)
        }
        return clean(name) ?? url.lastPathComponent
    }

    /// Accepts "1959", "1959-08-17", "2001/03" and similar.
    static func year(from releaseDate: String?) -> Int? {
        guard let text = clean(releaseDate),
              let range = text.range(of: #"\d{4}"#, options: .regularExpression),
              let year = Int(text[range]),
              (1000...9999).contains(year) else { return nil }
        return year
    }

    /// Sorting key that files "The Beatles" under B.
    static func sortKey(_ name: String) -> String {
        let lower = name.lowercased()
        for prefix in ["the ", "a "] where lower.hasPrefix(prefix) && lower.count > prefix.count {
            return String(lower.dropFirst(prefix.count))
        }
        return lower
    }
}
