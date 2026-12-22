import Foundation

/// Identifiers in each model call are local to its batch. Translate back to
/// catalogue offsets before combining results from different batches.
enum Curator {
    struct Record: Sendable {
        let artist: String
        let title: String
        let album: String
        let genre: String
        let year: Int?
        let duration: Double

        var row: String {
            "\(artist.prefix(48)) | \(title.prefix(64)) | \(album.prefix(44)) | \(genre.prefix(32)) | \(year.map(String.init) ?? "?")"
        }
    }

    struct SetList: Sendable {
        let order: [Int]
        let artists: [String]
        let note: String?
    }

    typealias Progress = @Sendable (String) async -> Void

    static func curate(_ records: [Record], prompt: String, minutes: Int,
                       progress: Progress) async throws -> SetList {
        let byArtist = Dictionary(grouping: records.indices) { records[$0].artist }
        let catalogue = byArtist.keys.filter { !$0.isEmpty && $0 != "Unknown Artist" }.sorted()
        guard !catalogue.isEmpty else { throw Ollama.Failure.invalid }
        let artistTask = "Rank up to 16 of these artists by musical fit, requested artists first, then peers and influences. Include varied companions."
        var names: [String] = []
        for start in stride(from: 0, to: catalogue.count, by: 200) {
            let batch = Array(catalogue[start..<min(start + 200, catalogue.count)])
            await progress("Finding artists · \(start / 200 + 1) of \((catalogue.count + 199) / 200)")
            let picks = try await Ollama.rank(prompt, task: artistTask, rows: batch.map { String($0.prefix(64)) }, limit: 16)
            names += picks.ids.map { batch[$0] }
        }
        // Compare the best matches across the alphabet, not just the first page.
        while names.count > 16 {
            await progress("Comparing \(names.count) artists")
            var finalists: [String] = []
            for start in stride(from: 0, to: names.count, by: 200) {
                let batch = Array(names[start..<min(start + 200, names.count)])
                let picks = try await Ollama.rank(prompt, task: artistTask, rows: batch.map { String($0.prefix(64)) }, limit: 16)
                finalists += picks.ids.prefix(16).map { batch[$0] }
            }
            names = finalists
        }
        let candidates = names.flatMap { byArtist[$0] ?? [] }
        var preferred: [Int] = []
        for start in stride(from: 0, to: candidates.count, by: 60) {
            let batch = Array(candidates[start..<min(start + 60, candidates.count)])
            await progress("Choosing recordings · \(start / 60 + 1) of \((candidates.count + 59) / 60)")
            let picks = try await Ollama.rank(prompt, task: """
                Rank the best 24 recordings for this mood and era. Include each artist where possible.
                Columns are artist, title, album, genre, year.
                """, rows: batch.map { records[$0].row }, limit: 24)
            preferred += picks.ids.map { batch[$0] }
        }
        let selected = fit(records, artists: names, ranked: preferred + candidates, minutes: minutes)
        var order: [Int] = []
        var note: String?
        for start in stride(from: 0, to: selected.count, by: 40) {
            let batch = Array(selected[start..<min(start + 40, selected.count)])
            await progress("Sequencing · \(start / 40 + 1) of \((selected.count + 39) / 40)")
            let picks = try await Ollama.rank(prompt, task: """
                Arrange all these recordings into a flowing listening sequence. Open with row 1.
                Avoid adjacent repeats of an artist. \(start == 0 ? "Write one sentence of sleeve notes in note about the musical choices." : "")
                """, rows: batch.map { records[$0].row }, limit: batch.count, notes: start == 0)
            if start == 0 { note = picks.note }
            var seen = Set<Int>()
            let sequence = ([0] + picks.ids + Array(batch.indices)).filter { seen.insert($0).inserted }
            order += sequence.map { batch[$0] }
        }
        return SetList(order: order, artists: names, note: note)
    }

    static func fit(_ records: [Record], artists: [String], ranked: [Int], minutes: Int) -> [Int] {
        var seen = Set<String>()
        let unique = ranked.filter {
            let song = records[$0]
            return seen.insert(song.artist.lowercased() + "\u{1F}" + song.title.lowercased()).inserted
        }
        var groups = Dictionary(grouping: unique.reversed()) { records[$0].artist }
        var remaining = minutes == 0 ? Double.infinity : Double(minutes * 60)
        var result: [Int] = []
        repeat {
            let before = result.count
            for artist in artists {
                while let i = groups[artist]?.popLast() {
                    let length = max(0, records[i].duration)
                    guard length <= remaining else { continue }
                    result.append(i)
                    remaining -= length
                    break
                }
            }
            if result.count == before { break }
        } while remaining > 0
        return result
    }
}
