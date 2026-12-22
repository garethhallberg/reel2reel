import Foundation
import SwiftData

/// The last result for one file, good or bad. Kept in its own store, apart from the library.
@Model
final class SavedAnalysis {
    @Attribute(.unique) var path: String
    var modified: Date
    var byteSize: Int64
    var version: Int
    var measuredAt: Date
    /// Encoded `TrackMeasurements`, or nil when the file couldn't be measured.
    var results: Data?
    var failure: String?

    init(path: String, revision: FileRevision, version: Int) {
        self.path = path
        modified = revision.modified
        byteSize = revision.byteSize
        self.version = version
        measuredAt = .now
    }
}

/// Exactly which copy of a file was measured.
struct FileRevision: Equatable, Sendable {
    let modified: Date
    let byteSize: Int64

    /// Nil when the file can't be reached or has no date, so nothing about it can be trusted.
    init?(of url: URL) {
        // Not URL resource values, which are cached and could hide a change.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)),
              let modified = attributes[.modificationDate] as? Date,
              let size = attributes[.size] as? NSNumber else { return nil }
        self.modified = modified
        byteSize = size.int64Value
    }
}

/// Reads and writes saved measurements away from the main actor. Disposable: anything missing,
/// unreadable or out of date is simply measured again.
@ModelActor
actor MeasurementCache {
    enum Saved {
        case measured(TrackMeasurements)
        case failed(String)
    }

    /// Opens the store, replacing it if it's damaged. Only this store's own files are ever removed.
    static func container(at url: URL) throws -> ModelContainer {
        do {
            return try open(url)
        } catch {
            for suffix in ["", "-wal", "-shm"] {
                try? FileManager.default.removeItem(atPath: url.path(percentEncoded: false) + suffix)
            }
            return try open(url)
        }
    }

    private static func open(_ url: URL) throws -> ModelContainer {
        let schema = Schema([SavedAnalysis.self])
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        _ = try ModelContext(container).fetchCount(FetchDescriptor<SavedAnalysis>())
        return container
    }

    func saved(_ path: String, _ revision: FileRevision) -> Saved? {
        guard let entry = try? entry(path), entry.version == TrackMeasurements.currentVersion,
              entry.modified == revision.modified, entry.byteSize == revision.byteSize else { return nil }
        if let failure = entry.failure { return .failed(failure) }
        guard let data = entry.results,
              let results = try? JSONDecoder().decode(TrackMeasurements.self, from: data) else { return nil }
        return .measured(results)
    }

    func save(_ results: TrackMeasurements, for path: String, _ revision: FileRevision) throws {
        try write(path, revision, version: results.version, results: JSONEncoder().encode(results), failure: nil)
    }

    /// Remembers a bad file, unless this same copy was measured successfully before.
    func saveFailure(_ reason: String, for path: String, _ revision: FileRevision) throws {
        if case .measured = saved(path, revision) { return }
        try write(path, revision, version: TrackMeasurements.currentVersion, results: nil, failure: reason)
    }

    private func write(_ path: String, _ revision: FileRevision, version: Int, results: Data?, failure: String?) throws {
        do {
            let entry: SavedAnalysis
            if let existing = try self.entry(path) {
                entry = existing
            } else {
                entry = SavedAnalysis(path: path, revision: revision, version: version)
                modelContext.insert(entry)
            }
            entry.modified = revision.modified
            entry.byteSize = revision.byteSize
            entry.version = version
            entry.measuredAt = .now
            entry.results = results
            entry.failure = failure
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private func entry(_ path: String) throws -> SavedAnalysis? {
        try modelContext.fetch(FetchDescriptor<SavedAnalysis>(predicate: #Predicate { $0.path == path })).first
    }
}
