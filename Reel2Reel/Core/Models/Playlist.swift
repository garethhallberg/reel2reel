import Foundation
import SwiftData

/// A playlist. In the interface these are "reels".
@Model
final class Playlist {
    var name: String
    var createdAt: Date
    var sleeveData: Data?
    var sleeveNote: String?

    @Relationship(deleteRule: .cascade, inverse: \PlaylistEntry.playlist)
    var entries: [PlaylistEntry] = []

    init(name: String, createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }

    var orderedEntries: [PlaylistEntry] { entries.sorted { $0.position < $1.position } }
    var tracks: [Track] { orderedEntries.compactMap(\.track) }
    var totalDuration: TimeInterval { tracks.reduce(0) { $0 + $1.duration } }

    func append(_ newTracks: [Track]) {
        var next = (entries.map(\.position).max() ?? -1) + 1
        for track in newTracks {
            entries.append(PlaylistEntry(position: next, track: track))
            next += 1
        }
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let reordered = Reorder.move(orderedEntries, fromOffsets: source, toOffset: destination)
        for (index, entry) in reordered.enumerated() { entry.position = index }
    }

    func remove(atOffsets offsets: IndexSet) {
        let current = orderedEntries
        for index in offsets where current.indices.contains(index) {
            let entry = current[index]
            entries.removeAll { $0.persistentModelID == entry.persistentModelID }
            modelContext?.delete(entry)
        }
        for (index, entry) in orderedEntries.enumerated() { entry.position = index }
    }
}

@Model
final class PlaylistEntry {
    var position: Int
    var track: Track?
    var playlist: Playlist?

    init(position: Int, track: Track) {
        self.position = position
        self.track = track
    }
}

/// List reordering without pulling SwiftUI into the model layer.
enum Reorder {
    static func move<T>(_ items: [T], fromOffsets source: IndexSet, toOffset destination: Int) -> [T] {
        let moving = source.sorted().map { items[$0] }
        var result: [T] = []
        var insertAt = destination
        for (index, item) in items.enumerated() {
            if source.contains(index) {
                if index < destination { insertAt -= 1 }
                continue
            }
            result.append(item)
        }
        result.insert(contentsOf: moving, at: max(0, min(insertAt, result.count)))
        return result
    }
}
