import Foundation

/// Clues for poorly tagged singles and reissues. Never infer speed from a tag.
enum Garage {
    static func normalise(_ value: String) -> String {
        value.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }

    private static let pioneers: Set<String> = [
        "the sonics", "the seeds", "the standells", "the music machine", "the chocolate watchband",
        "the electric prunes", "the count five", "count five", "the shadows of knight",
        "the 13th floor elevators", "13th floor elevators", "the monks", "the remains"
    ]

    static func matches(_ song: ReelRecipe.Song, decade: Int?, aliases: [String]) -> Bool {
        let genre = normalise(song.genre ?? "")
        let album = normalise(song.album.title)
        let tags = " " + genre + " "
        let sleeve = " " + album + " "
        let sixties = ["60s", "60 s", "1960s", "sixties"].contains {
            sleeve.contains(" \($0) ") || tags.contains(" \($0) ")
        }
        if let decade {
            // Explicit era labels on compilations can be more useful than a reissue date.
            if sixties {
                guard decade == 1960 else { return false }
            } else if let year = song.year, year > 0 {
                guard (decade..<(decade + 10)).contains(year) else { return false }
            } else if decade != 1960 || !pioneers.contains(normalise(song.artist)) {
                return false
            }
        }
        if aliases.contains(where: { tags.contains(" \($0) ") }) { return true }
        if ["uk garage", "garage house", "speed garage", "future garage", "garage revival"].contains(where: genre.contains) {
            return false
        }
        let clues = ["garage", "garagerock", "garagepunk", "fuzz punk", "proto punk", "protopunk", "freakbeat"]
        return clues.contains { tags.contains(" \($0) ") || sleeve.contains(" \($0) ") }
            || pioneers.contains(normalise(song.artist))
    }
}
