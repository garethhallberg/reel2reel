import Foundation

struct ScannedFile: Sendable {
    let url: URL
    let path: String
    let modified: Date
}

/// Walks folders for audio files. Synchronous on purpose: call it from a background actor.
enum FileScanner {
    static func audioFiles(in folders: [URL], extensions: Set<String> = TagReader.supportedExtensions) -> [ScannedFile] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey]
        var found: [ScannedFile] = []
        for folder in folders {
            guard let enumerator = FileManager.default.enumerator(
                at: folder,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }

            while let url = enumerator.nextObject() as? URL {
                guard extensions.contains(url.pathExtension.lowercased()),
                      let values = try? url.resourceValues(forKeys: Set(keys)),
                      values.isRegularFile == true else { continue }
                found.append(ScannedFile(
                    url: url,
                    path: url.path(percentEncoded: false),
                    modified: values.contentModificationDate ?? .distantPast
                ))
            }
        }
        return found
    }

    /// Folder path with a trailing slash, so "/Music" doesn't match "/Music Old".
    static func rootPrefix(_ folder: URL) -> String {
        let path = folder.path(percentEncoded: false)
        return path.hasSuffix("/") ? path : path + "/"
    }
}
