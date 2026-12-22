import Foundation

struct ScannedFile: Sendable {
    let url: URL
    let path: String
    let modified: Date
}

struct FolderScan: Sendable {
    var files: [ScannedFile] = []
    /// Folders and files that couldn't be read, such as a disconnected drive.
    /// Nothing is known about what's inside them, so it can't be called deleted.
    var unreadable: [URL] = []

    func couldHide(_ path: String) -> Bool {
        unreadable.contains {
            let place = $0.path(percentEncoded: false)
            return path == place || path.hasPrefix(FileScanner.rootPrefix($0))
        }
    }
}

/// Walks folders for audio files. Synchronous on purpose: call it from a background actor.
enum FileScanner {
    static func audioFiles(in folders: [URL], extensions: Set<String> = TagReader.supportedExtensions) -> FolderScan {
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey]
        var scan = FolderScan()
        for folder in folders {
            guard let enumerator = FileManager.default.enumerator(
                at: folder,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { url, _ in
                    scan.unreadable.append(url)
                    return true
                }
            ) else {
                scan.unreadable.append(folder)
                continue
            }

            while let url = enumerator.nextObject() as? URL {
                guard extensions.contains(url.pathExtension.lowercased()) else { continue }
                guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
                    scan.unreadable.append(url)
                    continue
                }
                guard values.isRegularFile == true else { continue }
                scan.files.append(ScannedFile(
                    url: url,
                    path: url.path(percentEncoded: false),
                    modified: values.contentModificationDate ?? .distantPast
                ))
            }
            // The drive may have gone before or during the walk.
            if (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) == nil {
                scan.unreadable.append(folder)
            }
        }
        return scan
    }

    /// Folder path with a trailing slash, so "/Music" doesn't match "/Music Old".
    static func rootPrefix(_ folder: URL) -> String {
        let path = folder.path(percentEncoded: false)
        return path.hasSuffix("/") ? path : path + "/"
    }
}
