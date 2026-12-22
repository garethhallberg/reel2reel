import Foundation
import SwiftData
import Testing
@testable import Reel2Reel

/// A disposable folder. Remove it at the end of the test.
private struct Scratch {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    func remove() { try? FileManager.default.removeItem(at: url) }

    func file(_ name: String, _ text: String = "music") throws -> URL {
        let file = url.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        return file
    }
}

/// Stands in for the analyser and counts how often a file is really decoded.
private final class Decoder: @unchecked Sendable {
    private let lock = NSLock()
    private var calls = 0
    private let body: @Sendable (URL, Int) throws -> TrackMeasurements

    init(_ body: @escaping @Sendable (URL, Int) throws -> TrackMeasurements = { _, call in Decoder.reading(Double(call)) }) {
        self.body = body
    }

    var count: Int { lock.withLock { calls } }

    func measure(_ url: URL) throws -> TrackMeasurements {
        let call = lock.withLock {
            calls += 1
            return calls
        }
        return try body(url, call)
    }

    static func reading(_ energy: Double = 50, version: Int = TrackMeasurements.currentVersion) -> TrackMeasurements {
        TrackMeasurements(version: version, duration: 125.5, tempo: .unknown(.unstablePulse),
                          energy: Reading(energy, confidence: 0.7), loudness: Reading(-9.84),
                          leadingQuiet: Reading(0.3), trailingQuiet: Reading(2, confidence: 0.4, issue: .uncertainEdge),
                          flags: [.durationMismatch])
    }
}

@Suite("Measurement cache")
struct MeasurementCacheTests {
    /// Opens the store afresh each time, like a new launch.
    private func analyser(_ folder: Scratch, _ decoder: Decoder) throws -> CachedAnalyser {
        let container = try MeasurementCache.container(at: folder.url.appendingPathComponent("Analysis.store"))
        return CachedAnalyser(cache: MeasurementCache(modelContainer: container)) { url, _ in try decoder.measure(url) }
    }

    @Test func secondRequestIsReadBackAfterReopening() async throws {
        let folder = try Scratch(), decoder = Decoder()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let first = try await analyser(folder, decoder).result(for: song)
        let second = try await analyser(folder, decoder).result(for: song)
        #expect(!first.wasSaved)
        #expect(second.wasSaved)
        #expect(second.measurements == Decoder.reading(1))
        #expect(decoder.count == 1)
    }

    @Test func changedFileIsMeasuredAgain() async throws {
        let folder = try Scratch(), decoder = Decoder()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let analyser = try analyser(folder, decoder)
        _ = try await analyser.result(for: song)
        // Same length, and well inside the indexer's one-second tolerance.
        let modified = try #require(FileRevision(of: song)).modified
        try FileManager.default.setAttributes([.modificationDate: modified.addingTimeInterval(0.25)], ofItemAtPath: song.path)
        #expect(try await analyser.result(for: song).measurements == Decoder.reading(2))
        // Same date, different length.
        let date = try #require(FileRevision(of: song)).modified
        try Data("longer music".utf8).write(to: song)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: song.path)
        #expect(try await analyser.result(for: song).measurements == Decoder.reading(3))
    }

    @Test func renamedFileIsANewTrack() async throws {
        let folder = try Scratch(), decoder = Decoder()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let analyser = try analyser(folder, decoder)
        _ = try await analyser.result(for: song)
        let renamed = folder.url.appendingPathComponent("renamed.mp3")
        try FileManager.default.moveItem(at: song, to: renamed)
        #expect(try await analyser.result(for: renamed).wasSaved == false)
        #expect(decoder.count == 2)
    }

    @Test func olderAnalysisIsNotUsed() async throws {
        let folder = try Scratch(), decoder = Decoder()
        defer { folder.remove() }
        let old = Decoder { _, _ in Decoder.reading(1, version: TrackMeasurements.currentVersion - 1) }
        let song = try folder.file("song.mp3")
        _ = try await analyser(folder, old).result(for: song)
        #expect(try await analyser(folder, decoder).result(for: song).wasSaved == false)
        #expect(decoder.count == 1)
    }

    @Test func askingAgainMeasuresAgain() async throws {
        let folder = try Scratch(), decoder = Decoder()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let analyser = try analyser(folder, decoder)
        _ = try await analyser.result(for: song)
        #expect(try await analyser.result(for: song, again: true).measurements == Decoder.reading(2))
        let saved = try await analyser.result(for: song)
        #expect(saved.wasSaved)
        #expect(saved.measurements == Decoder.reading(2))
    }

    @Test func fileReplacedDuringTheReadIsMeasuredOnceMore() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let decoder = Decoder { url, call in
            if call == 1 { try Data("a different recording".utf8).write(to: url) }
            return Decoder.reading(Double(call))
        }
        let analyser = try analyser(folder, decoder)
        #expect(try await analyser.result(for: song).measurements == Decoder.reading(2))
        #expect(try await analyser.result(for: song).measurements == Decoder.reading(2))
        #expect(decoder.count == 2)
    }

    @Test func fileThatKeepsChangingIsNeverSaved() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let restless = Decoder { url, call in
            try Data(String(repeating: "x", count: call + 20).utf8).write(to: url)
            return Decoder.reading()
        }
        await #expect(throws: AnalysisError.changing) { try await analyser(folder, restless).result(for: song) }
        #expect(restless.count == 2)
        #expect(try await analyser(folder, Decoder()).result(for: song).wasSaved == false)
    }

    @Test func damagedFileIsRememberedUntilItChanges() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let decoder = Decoder { _, _ in throw AnalysisError.empty }
        await #expect(throws: AnalysisError.empty) { try await analyser(folder, decoder).result(for: song) }
        await #expect(throws: AnalysisError.failedBefore(AnalysisError.empty.localizedDescription)) {
            try await analyser(folder, decoder).result(for: song)
        }
        #expect(decoder.count == 1)
        await #expect(throws: AnalysisError.empty) { try await analyser(folder, decoder).result(for: song, again: true) }
        #expect(decoder.count == 2)
        try Data("a good copy".utf8).write(to: song)
        #expect(try await analyser(folder, Decoder()).result(for: song).measurements == Decoder.reading(1))
    }

    @Test func passingReadErrorIsTriedTwice() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let decoder = Decoder { _, call in
            if call == 1 { throw AnalysisError.unreadable("busy") }
            return Decoder.reading()
        }
        #expect(try await analyser(folder, decoder).result(for: song).measurements == Decoder.reading())
        #expect(decoder.count == 2)
    }

    @Test func offlineFileKeepsItsSavedResult() async throws {
        let folder = try Scratch(), decoder = Decoder()
        defer { folder.remove() }
        let song = try folder.file("drive/song.mp3")
        let drive = song.deletingLastPathComponent(), away = folder.url.appendingPathComponent("away")
        let analyser = try analyser(folder, decoder)
        _ = try await analyser.result(for: song)
        try FileManager.default.moveItem(at: drive, to: away)
        await #expect(throws: AnalysisError.unavailable) { try await analyser.result(for: song) }
        await #expect(throws: AnalysisError.unavailable) { try await analyser.result(for: song, again: true) }
        try FileManager.default.moveItem(at: away, to: drive)
        #expect(try await analyser.result(for: song).wasSaved)
        #expect(decoder.count == 1)
    }

    @Test func driveLostDuringTheReadIsNotADamagedFile() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let decoder = Decoder { url, _ in
            try FileManager.default.removeItem(at: url)
            throw AnalysisError.unreadable("gone")
        }
        await #expect(throws: AnalysisError.unavailable) { try await analyser(folder, decoder).result(for: song) }
        #expect(decoder.count == 1)
    }

    @Test func cancelledMeasurementIsNotSaved() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let decoder = Decoder { _, _ in
            withUnsafeCurrentTask { $0?.cancel() }
            return Decoder.reading()
        }
        let analyser = try analyser(folder, decoder)
        await #expect(throws: CancellationError.self) { try await Task { try await analyser.result(for: song) }.value }
        #expect(try await self.analyser(folder, Decoder()).result(for: song).wasSaved == false)
    }

    @Test func damagedCacheIsReplacedAndItsNeighbourIsLeftAlone() async throws {
        let folder = try Scratch()
        defer { folder.remove() }
        let song = try folder.file("song.mp3")
        let library = try folder.file("default.store", "the listener's library")
        _ = try folder.file("Analysis.store", String(repeating: "not a database ", count: 1_000))
        let analyser = try analyser(folder, Decoder())
        _ = try await analyser.result(for: song)
        #expect(try await analyser.result(for: song).wasSaved)
        #expect(try String(contentsOf: library, encoding: .utf8) == "the listener's library")
    }
}

@Suite("Library safety")
struct LibrarySafetyTests {
    @Test func testsNeverOpenTheRealLibrary() throws {
        #expect(AppStores.isTesting)
        let container = try AppStores.library()
        #expect(container.configurations.map(\.isStoredInMemoryOnly) == [true])
    }

    /// The library's own tables are the ones Build 8 made. Measurements live in another file.
    @Test func librarySchemaIsUnchanged() {
        #expect(Set(AppStores.librarySchema.entities.map(\.name)) == ["Track", "Playlist", "PlaylistEntry", "MusicFolder"])
    }

    private func library() throws -> ModelContainer {
        try ModelContainer(for: AppStores.librarySchema,
                           configurations: ModelConfiguration(schema: AppStores.librarySchema, isStoredInMemoryOnly: true))
    }

    @Test @MainActor func missingDriveKeepsTracksAndReels() async throws {
        let folder = try Scratch(), container = try library()
        defer { folder.remove() }
        let kept = try folder.file("drive/a.mp3"), gone = try folder.file("disk/b.mp3")
        _ = try folder.file("disk/c.mp3")
        let roots = [kept, gone].map { $0.deletingLastPathComponent() }
        let indexer = LibraryIndexer(modelContainer: container)
        #expect(try await indexer.scan(folders: roots) { _, _ in }.added == 3)
        let reel = Playlist(name: "Reel")
        container.mainContext.insert(reel)
        reel.append(try container.mainContext.fetch(FetchDescriptor<Track>()))
        try container.mainContext.save()

        // One drive goes away. On the other, a file really is deleted.
        try FileManager.default.moveItem(at: roots[0], to: folder.url.appendingPathComponent("away"))
        try FileManager.default.removeItem(at: gone)
        #expect(try await indexer.scan(folders: roots) { _, _ in }.removed == 1)
        let context = ModelContext(container)
        #expect(Set(try context.fetch(FetchDescriptor<Track>()).map(\.url.lastPathComponent)) == ["a.mp3", "c.mp3"])
        #expect(try context.fetchCount(FetchDescriptor<PlaylistEntry>()) == 2)
    }

    @Test func unreadableFolderKeepsItsTracks() async throws {
        let folder = try Scratch(), container = try library()
        let hidden = try folder.file("music/locked/a.mp3"), gone = try folder.file("music/open/b.mp3")
        let locked = hidden.deletingLastPathComponent()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
            folder.remove()
        }
        let indexer = LibraryIndexer(modelContainer: container)
        let root = folder.url.appendingPathComponent("music")
        _ = try await indexer.scan(folders: [root]) { _, _ in }
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        try FileManager.default.removeItem(at: gone)
        #expect(try await indexer.scan(folders: [root]) { _, _ in }.removed == 1)
        #expect(try ModelContext(container).fetch(FetchDescriptor<Track>()).map(\.title) == ["a"])
    }
}
