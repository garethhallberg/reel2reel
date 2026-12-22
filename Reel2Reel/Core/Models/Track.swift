import Foundation
import SwiftData

@Model
final class Track {
    #Index<Track>([\.title], [\.artist], [\.album])

    @Attribute(.unique) var path: String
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
    var dateAdded: Date

    @Relationship(deleteRule: .cascade, inverse: \PlaylistEntry.track)
    var playlistEntries: [PlaylistEntry] = []

    init(info: TrackInfo, dateAdded: Date = .now) {
        path = info.path
        title = TagNormaliser.trackTitle(info.title)
        artist = TagNormaliser.artistName(info.artist)
        album = info.album
        albumArtist = info.albumArtist.map(TagNormaliser.artistName)
        trackNumber = info.trackNumber
        discNumber = info.discNumber
        year = info.year
        genre = info.genre
        duration = info.duration
        format = info.format
        fileModified = info.fileModified
        self.dateAdded = dateAdded
    }

    func update(from info: TrackInfo) {
        title = TagNormaliser.trackTitle(info.title)
        artist = TagNormaliser.artistName(info.artist)
        album = info.album
        albumArtist = info.albumArtist.map(TagNormaliser.artistName)
        trackNumber = info.trackNumber
        discNumber = info.discNumber
        year = info.year
        genre = info.genre
        duration = info.duration
        format = info.format
        fileModified = info.fileModified
    }

    var hasDuration: Bool { duration.isFinite && duration > 0 }

    func cleanCachedTags() {
        let name = TagNormaliser.artistName(artist)
        let label = TagNormaliser.trackTitle(title)
        let shelf = albumArtist.map(TagNormaliser.artistName)
        if artist != name { artist = name }
        if title != label { title = label }
        if albumArtist != shelf { albumArtist = shelf }
    }

    var url: URL { URL(fileURLWithPath: path) }

    /// The artist an album is filed under.
    var shelfArtist: String { albumArtist ?? artist }
}

extension Track {
    /// Search across title, artist and album. `nil` means "everything".
    static func matching(_ text: String) -> Predicate<Track>? {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return nil }
        return #Predicate<Track> {
            $0.title.localizedStandardContains(query)
                || $0.artist.localizedStandardContains(query)
                || $0.album.localizedStandardContains(query)
        }
    }
}

enum TrackSort: String, CaseIterable, Sendable {
    case title, artist, album, duration

    var descriptors: [SortDescriptor<Track>] {
        switch self {
        case .title:
            [SortDescriptor(\.title), SortDescriptor(\.artist)]
        case .artist:
            [SortDescriptor(\.artist), SortDescriptor(\.album), SortDescriptor(\.discNumber), SortDescriptor(\.trackNumber)]
        case .album:
            [SortDescriptor(\.album), SortDescriptor(\.discNumber), SortDescriptor(\.trackNumber)]
        case .duration:
            [SortDescriptor(\.duration, order: .reverse)]
        }
    }
}
