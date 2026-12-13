import Foundation
import SFBAudioEngine

/// Reads tags and duration through SFBAudioEngine, which (unlike AVFoundation) understands Ogg Vorbis.
enum TagReader {
    /// The formats we index, limited to what this build of SFBAudioEngine can open.
    static let supportedExtensions: Set<String> = {
        let wanted: Set<String> = ["mp3", "wav", "ogg", "oga", "opus", "flac", "m4a", "aif", "aiff"]
        let available = Set(AudioFile.supportedPathExtensions.map { $0.lowercased() })
        return wanted.intersection(available)
    }()

    static func read(_ url: URL, modified: Date) -> TrackInfo {
        let file = try? AudioFile(readingPropertiesAndMetadataFrom: url)
        let metadata = file?.metadata
        return TrackInfo(
            path: url.path(percentEncoded: false),
            title: TagNormaliser.clean(metadata?.title) ?? TagNormaliser.titleFromFilename(url),
            artist: TagNormaliser.clean(metadata?.artist)
                ?? TagNormaliser.clean(metadata?.albumArtist)
                ?? TagNormaliser.unknownArtist,
            album: TagNormaliser.clean(metadata?.albumTitle) ?? TagNormaliser.unknownAlbum,
            albumArtist: TagNormaliser.clean(metadata?.albumArtist),
            trackNumber: metadata?.trackNumber,
            discNumber: metadata?.discNumber,
            year: TagNormaliser.year(from: metadata?.releaseDate),
            genre: TagNormaliser.clean(metadata?.genre),
            duration: file?.properties.duration ?? 0,
            format: url.pathExtension.uppercased(),
            fileModified: modified
        )
    }
}
