import Foundation
import SwiftData

/// Where the app keeps its data. The library and the measurements are separate files, so
/// measurements can be thrown away without touching tracks, reels or folder access.
enum AppStores {
    static let librarySchema = Schema([Track.self, Playlist.self, PlaylistEntry.self, MusicFolder.self])

    /// True inside the test runner, which launches the whole app.
    static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    static func library() throws -> ModelContainer {
        try ModelContainer(for: librarySchema,
                           configurations: ModelConfiguration(schema: librarySchema, isStoredInMemoryOnly: isTesting))
    }

    /// Falls back to memory, so a problem here never stops the app from opening.
    static func measurements() throws -> ModelContainer {
        if !isTesting {
            let folder = URL.applicationSupportDirectory
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if let container = try? MeasurementCache.container(at: folder.appending(path: "Analysis.store")) { return container }
        }
        let schema = Schema([SavedAnalysis.self])
        return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
    }
}
