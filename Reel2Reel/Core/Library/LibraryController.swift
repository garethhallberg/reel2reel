import Foundation
import Observation
import SwiftData

/// Owns the music folders and runs scans. Shared through the environment.
@MainActor
@Observable
final class LibraryController {
    var isPickingFolder = false
    var errorMessage: String?
    private(set) var isScanning = false
    private(set) var scannedCount = 0
    private(set) var scanTotal = 0
    private(set) var lastSummary: ScanSummary?
    private(set) var folders: [URL] = []

    @ObservationIgnored let analyser: CachedAnalyser
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private var hasRestored = false

    init(container: ModelContainer, analyser: CachedAnalyser) {
        self.container = container
        self.analyser = analyser
    }

    var scanFraction: Double {
        scanTotal > 0 ? Double(scannedCount) / Double(scanTotal) : 0
    }

    /// Reopens saved folders at launch, then rescans for changes. Asks for a folder on first run.
    func restoreFoldersAndRescan() async {
        guard !hasRestored else { return }
        hasRestored = true
        let context = container.mainContext
        let saved = (try? context.fetch(FetchDescriptor<MusicFolder>(sortBy: [SortDescriptor(\.addedAt)]))) ?? []
        for folder in saved {
            do {
                let (url, isStale) = try FolderAccess.resolve(folder.bookmark)
                guard url.startAccessingSecurityScopedResource() else { continue }
                if isStale, let fresh = try? FolderAccess.bookmark(for: url) {
                    folder.bookmark = fresh
                }
                folders.append(url)
            } catch {
                errorMessage = "Couldn't reopen \(folder.path). Add it again from File › Add Music Folder."
            }
        }
        try? context.save()

        if folders.isEmpty {
            isPickingFolder = true
        } else {
            await rescan()
        }
    }

    func addFolders(_ urls: [URL]) async {
        let context = container.mainContext
        for url in urls where !folders.contains(url) {
            guard url.startAccessingSecurityScopedResource() else { continue }
            do {
                let bookmark = try FolderAccess.bookmark(for: url)
                context.insert(MusicFolder(path: url.path(percentEncoded: false), bookmark: bookmark))
                folders.append(url)
            } catch {
                errorMessage = "Couldn't keep access to \(url.lastPathComponent): \(error.localizedDescription)"
            }
        }
        try? context.save()
        await rescan()
    }

    func rescan() async {
        guard !isScanning, !folders.isEmpty else { return }
        isScanning = true
        scannedCount = 0
        scanTotal = 0
        defer { isScanning = false }

        let indexer = LibraryIndexer(modelContainer: container)
        let folders = folders
        do {
            // The controller lives as long as the app and awaits this scan, so a strong capture is safe.
            lastSummary = try await indexer.scan(folders: folders) { done, total in
                Task { @MainActor in
                    self.scannedCount = done
                    self.scanTotal = total
                }
            }
        } catch {
            errorMessage = "The library scan stopped: \(error.localizedDescription)"
        }
    }
}
