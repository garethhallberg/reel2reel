import Foundation
import SwiftData

struct ScanSummary: Sendable, Equatable {
    var added = 0
    var updated = 0
    var removed = 0
    var total = 0
}

/// Indexes music folders into SwiftData off the main actor, saving in batches so the UI fills in as it goes.
@ModelActor
actor LibraryIndexer {
    private static let batchSize = 200

    func scan(folders: [URL], progress: @escaping @Sendable (Int, Int) -> Void) throws -> ScanSummary {
        let scan = FileScanner.audioFiles(in: folders)
        let files = scan.files
        var summary = ScanSummary(total: files.count)

        var existing: [String: Track] = [:]
        for track in try modelContext.fetch(FetchDescriptor<Track>()) {
            existing[track.path] = track
        }

        var seen = Set<String>()
        for (index, file) in files.enumerated() {
            seen.insert(file.path)
            if let track = existing[file.path] {
                if abs(track.fileModified.timeIntervalSince(file.modified)) > 1 {
                    track.update(from: TagReader.read(file.url, modified: file.modified))
                    summary.updated += 1
                } else {
                    track.cleanCachedTags()
                }
            } else {
                modelContext.insert(Track(info: TagReader.read(file.url, modified: file.modified)))
                summary.added += 1
            }

            if (index + 1) % Self.batchSize == 0 {
                try modelContext.save()
                progress(index + 1, files.count)
            }
        }

        // Forget files that have gone from the folders we just scanned. Deleting a track takes it off
        // its reels too, so keep any that a missing drive or locked folder could be hiding.
        let roots = folders.map(FileScanner.rootPrefix)
        for (path, track) in existing where !seen.contains(path) && roots.contains(where: { path.hasPrefix($0) })
            && !scan.couldHide(path) {
            modelContext.delete(track)
            summary.removed += 1
        }

        try modelContext.save()
        progress(files.count, files.count)
        return summary
    }
}
