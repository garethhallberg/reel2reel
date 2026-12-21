import Foundation

struct ArtistSummary: Identifiable, Hashable, Sendable {
    let name: String
    let trackCount: Int
    var id: String { name }
}

struct AlbumSummary: Identifiable, Hashable, Sendable {
    let title: String
    let artist: String
    let trackCount: Int
    let year: Int?
    var id: String { artist + "\u{1F}" + title }
}

/// Groups plain values into artists and albums. Pure, so it's easy to test.
enum LibraryGrouping {
    static func artists(_ names: [String]) -> [ArtistSummary] {
        var counts: [String: Int] = [:]
        for name in names { counts[name, default: 0] += 1 }
        return counts
            .map { ArtistSummary(name: $0.key, trackCount: $0.value) }
            .sorted { TagNormaliser.sortKey($0.name) < TagNormaliser.sortKey($1.name) }
    }

    struct AlbumKey: Hashable, Sendable { let title: String; let artist: String }

    struct AlbumInput: Sendable {
        let title: String
        let artist: String
        let year: Int?
    }

    static func albums(_ items: [AlbumInput]) -> [AlbumSummary] {
        var counts: [AlbumKey: (count: Int, year: Int?)] = [:]
        for item in items {
            let key = AlbumKey(title: item.title, artist: item.artist)
            let existing = counts[key]
            counts[key] = ((existing?.count ?? 0) + 1, existing?.year ?? item.year)
        }
        return counts
            .map { AlbumSummary(title: $0.key.title, artist: $0.key.artist, trackCount: $0.value.count, year: $0.value.year) }
            .sorted {
                let a = TagNormaliser.sortKey($0.artist), b = TagNormaliser.sortKey($1.artist)
                return a == b ? ($0.year ?? 0, $0.title) < ($1.year ?? 0, $1.title) : a < b
            }
    }
}
