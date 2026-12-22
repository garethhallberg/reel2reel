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
    private func song(_ shelf: String, _ artist: String, _ year: Int, _ title: String = "Hits") -> ReelRecipe.Song {
        .init(album: .init(title: title, artist: shelf), artist: artist, genre: "Garage Punk", year: year, duration: 180)
    }

    @Test func countsBeforeFiltering() throws {
        let songs = [song("Various", "A", 1965), song("Various", "B", 1972),
                     song("C", "C", 1966), song("D", "D", 1970)]
        #expect(try ReelRecipe(genre: "garage", decade: 1960).select(songs) == [2])
        #expect(try ReelRecipe().select(songs).sorted() == [2, 3])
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
            let ids = try await ReelRecipe().generate(in: container).ids
            let tracks = ids.compactMap { context.model(for: $0) as? Track }
            #expect(tracks.count == 3)
            order = tracks.map(\.title)
            let kept = Playlist(name: "The Forgotten 45s")
            context.insert(kept)
            kept.sleeveNote = "Rainy Sunday"
            kept.sleeveData = try JSONEncoder().encode(SleeveDesign(title: "Midnight Rain Tapes", note: "Dusk", palette: .dusk, motif: .rain, repeats: 8))
            kept.append(tracks)
            try context.save()
            _ = try await ReelRecipe().generate(in: container)
        }
        let reopened = try ModelContainer(for: schema, configurations: [config])
        let saved = try reopened.mainContext.fetch(FetchDescriptor<Playlist>())
        #expect(saved.first?.sleeveNote == "Rainy Sunday")
        #expect(saved.first?.sleeve?.title == "Midnight Rain Tapes")
        #expect(saved.first?.tracks.map(\.title) == order)
    }

    @Test func timingAndOrder() throws {
        let songs = [song("A", "A", 1965), song("A", "A", 1966, "Second"),
                     song("B", "B", 1965), song("B", "B", 1966, "Second")]
        let selection = try ReelRecipe(minutes: 9).select(songs)
        #expect(Set(selection).count == 3)
        #expect(selection.count == 3)
        #expect(songs[selection[0]].artist != songs[selection[1]].artist)
        #expect(songs[selection[1]].artist != songs[selection[2]].artist)
        #expect(try ReelRecipe(minutes: 1).select(songs).isEmpty)
    }
}

@Suite("Friday Night Garage")
struct GarageTests {
    func song(_ artist: String, _ genre: String?, _ year: Int?, _ title: String = "Song",
              album: String = "Collection") -> ReelRecipe.Song {
        .init(album: .init(title: album, artist: "Various"), artist: artist, genre: genre,
              year: year, duration: 150, title: title)
    }

    @Test func eraAndStyle() throws {
        let songs = [song("A", "Garage-Punk", 1965), song("B", "Rock", 1965),
                     song("C", "Garage Rock", 1998), song("D", "UK Garage", 1998),
                     song("E", nil, 2003, album: "Sixties Garage Gems"),
                     song("The Sonics", nil, nil), song("F", "Beat", 1966)]
        var recipe = ReelRecipe(kind: .garage, decade: 1960)
        #expect(try recipe.select(songs).sorted() == [0, 4, 5])
        recipe.genre = "Beat, Surf"
        #expect(try recipe.select(songs).sorted() == [0, 4, 5, 6])
        recipe.decade = nil
        #expect(try recipe.select(songs).sorted() == [0, 2, 4, 5, 6])
    }

    @Test func varietyAcrossCompilations() throws {
        let songs = [song("A", "Garage", 1965), song("A", "Garage", 1965, album: "Reissue"),
                     song("A", "Garage", 1965, "Other"), song("B", "Freakbeat", 1966),
                     song("C", "Proto-punk", 1967)]
        let picks = try ReelRecipe(kind: .garage, decade: 1960).select(songs)
        #expect(picks.count == 4)
        #expect(Set(picks.prefix(3).map { songs[$0].artist }).count == 3)
        #expect(picks.filter { $0 < 2 }.count == 1)
    }
}

@Suite("Artist & Friends")
struct FriendsTests {
    @Test func validatesModelResponse() throws {
        let data = Data(#"{"done":true,"response":"{\"ids\":[2,2,0,999,1],\"note\":\"Rainy Sunday\"}"}"#.utf8)
        let answer = try Ollama.parse(data, count: 2)
        #expect(answer.ids == [1, 0])
        #expect(answer.note == "Rainy Sunday")
        for bad in ["{}", #"{"done":false,"response":"{}"}"#, #"{"done":true,"response":"{\"ids\":[7]}"}"#] {
            #expect(throws: Ollama.Failure.self) { try Ollama.parse(Data(bad.utf8), count: 2) }
        }
    }

    @Test func keepsRankedTracksAndArtistVariety() {
        let songs = ["A","A","B","C","A"].enumerated().map { index, artist in
            Curator.Record(artist: artist, title: String(index % 3), album: "", genre: "",
                           year: nil, duration: index == 3 ? 800 : 180)
        }
        let ranked = [1, 0, 2, 3, 4, 1]
        #expect(Curator.fit(songs, artists: ["A","B","C"], ranked: ranked, minutes: 6) == [1,2])
        #expect(Curator.fit(songs, artists: ["A","B","C"], ranked: ranked, minutes: 0) == [1,2,3,0])
    }

    @Test func onlyOwnedTracksWithSeedFirst() throws {
        let songs = ["The Sonics", "Tom Waits", "Tom Waits", "Other"].map {
            ReelRecipe.Song(album: .init(title: "Hits", artist: "Various"), artist: $0,
                            genre: nil, year: nil, duration: 120, title: "Single")
        }
        let recipe = ReelRecipe(kind: .friends, artists: "Tom Waits; Sonics; Missing")
        let order = try recipe.select(songs)
        #expect(order.count == 2)
        #expect(order.map { songs[$0].artist } == ["Tom Waits", "The Sonics"])
    }
}

@Suite("Sleeve track listing")
struct SleevePageTests {
    @Test(arguments: [0, 1, 11, 16, 17, 32, 33, 100])
    func everyTrackAppearsOnce(count: Int) {
        let pages = max(1, (count + 15) / 16)
        let indices = (0..<pages).flatMap { SleevePages.range(page: $0, count: count) }
        #expect(indices == Array(0..<count))
        #expect(SleevePages.range(page: 0, count: count).count == min(16, count))
    }
}
