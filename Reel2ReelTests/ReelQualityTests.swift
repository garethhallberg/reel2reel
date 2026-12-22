import Foundation
import Testing
@testable import Reel2Reel

@Suite("Smart Reel quality")
struct ReelQualityTests {
    @Test func tags() {
        #expect(TagNormaliser.artistName("Waits Tom") == "Tom Waits")
        #expect(TagNormaliser.artistName("Drake, Nick") == "Nick Drake")
        #expect(TagNormaliser.artistName("Talking Heads") == "Talking Heads")
        #expect(TagNormaliser.trackTitle("11 - Some Velvet Morning") == "Some Velvet Morning")
        #expect(TagNormaliser.trackTitle("01. Long Black Train") == "Long Black Train")
        #expect(TagNormaliser.trackTitle("99 Luftballons") == "99 Luftballons")
        #expect(TagNormaliser.trackTitle("1969") == "1969")
        #expect(TagNormaliser.trackTitle("9-5") == "9-5")
    }

    @Test func creditsCountInEitherOrder() {
        let names = ["Nancy Sinatra & Lee Hazlewood", "Lee Hazlewood with Duane Eddy",
                     "Lee Hazlewood And Nina Lizell", "Lee Hazlewood", "Singer feat. Lee Hazlewood"]
        let artists = names + (1...8).map { "Band \($0)" }
        let pool = artists.enumerated().map { i, name in
            ReelOrder.Candidate(i, artist: name, title: "Song \(i)", duration: 150)
        }
        for balanced in [true, false] {
            let result = ReelOrder.arrange(pool, minutes: 45, balance: balanced)
            let slots = result.indices.filter { result[$0] < names.count }
            #expect(slots.count == 3)
            #expect(zip(slots, slots.dropFirst()).allSatisfy { $1 - $0 >= 4 })
        }
        #expect(ReelOrder.arrange(pool, minutes: 0).count == artists.count)
    }

    @Test func validCopyWinsAndDuplicateTagsAreMerged() {
        let pool = [
            ReelOrder.Candidate(0, artist: "Tom Waits", title: "Pony", duration: 0),
            ReelOrder.Candidate(1, artist: "Waits Tom", title: "02 - Pony", duration: 210),
            ReelOrder.Candidate(2, artist: "Tom Waits", title: "Pony", duration: 210)
        ]
        #expect(ReelOrder.arrange(pool, minutes: 45) == [1])
    }

    @Test func c60IsOneHourOfWholeSongs() throws {
        let songs = (0..<40).map { i in
            ReelRecipe.Song(album: .init(title: "Compilation", artist: "Various"), artist: "Artist \(i)",
                            genre: i == 0 ? "Folk" : "Garage Punk", year: 1966, duration: 180, title: "Track \(i)")
        }
        let recipe = ReelRecipe(kind: .c60, genre: "garage", decade: 1960)
        let order = try recipe.select(songs)
        #expect(Set(order).count == 20)
        #expect(!order.contains(0))
        #expect(order.reduce(0) { $0 + songs[$1].duration } == 3600)
    }

    @Test func invalidDurationsAcrossGenerators() throws {
        let lengths: [Double] = [0, -1, .nan, .infinity, 190]
        let songs = lengths.enumerated().map { i, length in
            ReelRecipe.Song(album: .init(title: "Release \(i)", artist: "Tom Waits"), artist: "Tom Waits",
                            genre: "Garage Punk", year: 1966, duration: length, title: "Track \(i)")
        }
        for kind in SmartKind.allCases {
            let recipe = ReelRecipe(kind: kind, artists: "Tom Waits")
            #expect(try recipe.select(songs) == [4])
        }
        let records = songs.map { Curator.Record(artist: $0.artist, title: $0.title, album: $0.album.title,
                                                 genre: "Garage Punk", year: $0.year, duration: $0.duration) }
        #expect(Curator.fit(records, artists: ["Tom Waits"], ranked: Array(records.indices), minutes: 45) == [4])
    }

    @Test func recipesRoundTripWithoutTracksOrModel() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = ReelRecipe(kind: .friends, artists: "Tom Waits; Nick Drake", minutes: 30)
        let saved = SavedRecipe(name: "Sunday", settings: settings, prompt: "Rainy Sunday")
        let garage = SavedRecipe(name: "Friday", settings: .init(kind: .garage, genre: "Surf", decade: 1960), prompt: "")
        try SavedRecipe.store([saved, garage], in: defaults)
        let reloaded = try #require(UserDefaults(suiteName: suite))
        #expect(SavedRecipe.read(reloaded) == [saved, garage])
        try SavedRecipe.store([garage], in: defaults)
        #expect(SavedRecipe.read(reloaded) == [garage])
    }
}
