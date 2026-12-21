import SwiftData
import CoreGraphics
import Foundation
import Testing
@testable import Reel2Reel

@Suite("Tag clean-up")
struct TagNormaliserTests {
    @Test func trimsAndDropsEmptyValues() {
        #expect(TagNormaliser.clean("  Miles Davis \n") == "Miles Davis")
        #expect(TagNormaliser.clean("   ") == nil)
        #expect(TagNormaliser.clean(nil) == nil)
    }

    @Test(arguments: [
        ("03 - So What.mp3", "So What"),
        ("12. Peace Piece.ogg", "Peace Piece"),
        ("my_great_song.wav", "my great song"),
        ("1999.mp3", "1999"),
    ])
    func titlesFromFilenames(file: String, expected: String) {
        #expect(TagNormaliser.titleFromFilename(URL(fileURLWithPath: "/Music/\(file)")) == expected)
    }

    @Test func yearsFromReleaseDates() {
        #expect(TagNormaliser.year(from: "1959") == 1959)
        #expect(TagNormaliser.year(from: "1959-08-17") == 1959)
        #expect(TagNormaliser.year(from: "released 2001/03") == 2001)
        #expect(TagNormaliser.year(from: "n/a") == nil)
    }

    @Test func sortKeysIgnoreLeadingArticles() {
        #expect(TagNormaliser.sortKey("The Beatles") == "beatles")
        #expect(TagNormaliser.sortKey("A Tribe Called Quest") == "tribe called quest")
        #expect(TagNormaliser.sortKey("The") == "the")
    }
}

@Suite("Time formatting")
struct FormattingTests {
    @Test func clockStrings() {
        #expect(TimeInterval(0).clockString == "0:00")
        #expect(TimeInterval(247.9).clockString == "4:07")
        #expect(TimeInterval(3729).clockString == "1:02:09")
        #expect(TimeInterval.nan.clockString == "0:00")
    }

    @Test func counterDigitsAreCapped() {
        #expect(String(TimeInterval(134).counterDigits) == "0214")
        #expect(String(TimeInterval(10 * 3600).counterDigits) == "9959")
    }
}

@Suite("Deck geometry")
struct DeckGeometryTests {
    @Test func tangentPointsLieOnBothCircles() {
        let c1 = CGPoint(x: 200, y: 175), c2 = CGPoint(x: 395, y: 318)
        for (p1, p2) in DeckGeometry.tangents(c1, 114, c2, 13) {
            #expect(abs(hypot(p1.x - c1.x, p1.y - c1.y) - 114) < 0.001)
            #expect(abs(hypot(p2.x - c2.x, p2.y - c2.y) - 13) < 0.001)
        }
    }

    @Test func tapeIsThreadedAtFullAndEmptyPacks() {
        let g = DeckGeometry(size: CGSize(width: 1280, height: 440))
        for fraction in [0.0, 0.5, 1.0] {
            let pack = ReelArtist.packRadius(fraction: fraction, reelRadius: g.reelRadius)
            #expect(g.supplyTangent(packRadius: pack) != nil)
            #expect(g.takeUpTangent(packRadius: pack) != nil)
        }
    }

    @Test func reelsStayInsideTheDeck() {
        let g = DeckGeometry(size: CGSize(width: 1200, height: 440))
        #expect(g.leftReel.x - g.reelRadius >= 0)
        #expect(g.rightReel.x + g.reelRadius <= 1200)
        #expect(g.rightReel.x - g.leftReel.x > g.reelDiameter)
    }

    @Test func packAreaTracksPlayingTime() {
        let r: CGFloat = 145
        let empty = ReelArtist.packRadius(fraction: 0, reelRadius: r)
        let half = ReelArtist.packRadius(fraction: 0.5, reelRadius: r)
        let full = ReelArtist.packRadius(fraction: 1, reelRadius: r)
        #expect(empty < half && half < full)
        let halfArea = half * half - empty * empty
        let fullArea = full * full - empty * empty
        #expect(abs(halfArea / fullArea - 0.5) < 0.0001)
    }
}

@Suite("Grouping and reordering")
struct LibraryGroupingTests {
    @Test func artistsAreCountedAndSortedIgnoringThe() {
        let artists = LibraryGrouping.artists(["The Zombies", "Bill Evans", "Bill Evans", "Aphex Twin"])
        #expect(artists.map(\.name) == ["Aphex Twin", "Bill Evans", "The Zombies"])
        #expect(artists.first { $0.name == "Bill Evans" }?.trackCount == 2)
    }

    @Test func albumsGroupByTitleAndArtist() {
        let albums = LibraryGrouping.albums([
            .init(title: "Kind of Blue", artist: "Miles Davis", year: 1959),
            .init(title: "Kind of Blue", artist: "Miles Davis", year: nil),
            .init(title: "Greatest Hits", artist: "Miles Davis", year: 1969),
            .init(title: "Greatest Hits", artist: "Steely Dan", year: 1978),
        ])
        #expect(albums.count == 3)
        #expect(albums.first { $0.title == "Kind of Blue" }?.trackCount == 2)
        #expect(albums.first { $0.title == "Kind of Blue" }?.year == 1959)
    }

    @Test func reorderMatchesListMoveSemantics() {
        let items = ["a", "b", "c", "d"]
        #expect(Reorder.move(items, fromOffsets: [0], toOffset: 3) == ["b", "c", "a", "d"])
        #expect(Reorder.move(items, fromOffsets: [3], toOffset: 0) == ["d", "a", "b", "c"])
        #expect(Reorder.move(items, fromOffsets: [0, 2], toOffset: 4) == ["b", "d", "a", "c"])
    }

    @Test func vuScalePutsZeroVUAtMinus18dBFS() {
        let zeroVU = Float(pow(10.0, -18.0 / 20.0))
        #expect(abs(PlayerEngine.vuPosition(rms: zeroVU) - 20.0 / 23.0) < 0.001)
        #expect(PlayerEngine.vuPosition(rms: 0) == 0)
        #expect(PlayerEngine.vuPosition(rms: 1) == 1)
    }
}

@Suite("Track scrubber")
struct ScrubScaleTests {
    @Test(arguments: [300.0, 440.0])
    func pointerMatchesIndexLine(width: Double) {
        let scale = ScrubScale(width: width)
        #expect(scale.fraction(at: -20) == 0)
        #expect(scale.fraction(at: width + 20) == 1)
        #expect(scale.fraction(at: width / 2) == 0.5)
        for fraction in [0.0, 0.25, 0.75, 1.0] {
            #expect(scale.fraction(at: scale.x(for: fraction)) == fraction)
        }
    }

    @Test func collapsedScale() {
        #expect(ScrubScale(width: 0).fraction(at: 10) == 0)
    }
}

@Suite("The Forgotten 45s")
struct ForgottenTests {
    private func song(_ shelf: String, _ artist: String, _ year: Int, _ title: String = "Hits") -> Forgotten45s.Song {
        .init(album: .init(title: title, artist: shelf), artist: artist, genre: "Garage Punk", year: year, duration: 180)
    }

    @Test func countsBeforeFiltering() throws {
        let songs = [song("Various", "A", 1965), song("Various", "B", 1972),
                     song("C", "C", 1966), song("D", "D", 1970)]
        #expect(try Forgotten45s(genre: "garage", decade: 1960).select(songs) == [2])
        #expect(try Forgotten45s().select(songs).sorted() == [2, 3])
    }

    @Test @MainActor func keepPreservesOrderAcrossReload() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let schema = Schema([Track.self, Playlist.self, PlaylistEntry.self])
        let config = ModelConfiguration(schema: schema, url: folder.appendingPathComponent("test.store"))
        let order: [String]
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = container.mainContext
            for title in ["A", "B", "C"] {
                context.insert(Track(info: TrackInfo(path: "/music/\(title)", title: title, artist: title,
                    album: "Single", duration: 180, format: "WAV", fileModified: .now)))
            }
            try context.save()
            let ids = try await Forgotten45s().generate(in: container)
            let tracks = ids.compactMap { context.model(for: $0) as? Track }
            #expect(tracks.count == 3)
            order = tracks.map(\.title)
            let kept = Playlist(name: "The Forgotten 45s")
            context.insert(kept)
            kept.append(tracks)
            try context.save()
            _ = try await Forgotten45s().generate(in: container)
        }
        let reopened = try ModelContainer(for: schema, configurations: [config])
        let saved = try reopened.mainContext.fetch(FetchDescriptor<Playlist>())
        #expect(saved.first?.tracks.map(\.title) == order)
    }

    @Test func timingAndOrder() throws {
        let songs = [song("A", "A", 1965), song("A", "A", 1966, "Second"),
                     song("B", "B", 1965), song("B", "B", 1966, "Second")]
        let selection = try Forgotten45s(minutes: 9).select(songs)
        #expect(Set(selection).count == 3)
        #expect(selection.count == 3)
        #expect(songs[selection[0]].artist != songs[selection[1]].artist)
        #expect(songs[selection[1]].artist != songs[selection[2]].artist)
        #expect(try Forgotten45s(minutes: 1).select(songs).isEmpty)
    }
}
