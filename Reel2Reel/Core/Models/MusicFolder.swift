import Foundation
import SwiftData

/// A folder the user chose, kept as a security-scoped bookmark so the sandboxed app can reopen it.
@Model
final class MusicFolder {
    @Attribute(.unique) var path: String
    var bookmark: Data
    var addedAt: Date

    init(path: String, bookmark: Data, addedAt: Date = .now) {
        self.path = path
        self.bookmark = bookmark
        self.addedAt = addedAt
    }
}
