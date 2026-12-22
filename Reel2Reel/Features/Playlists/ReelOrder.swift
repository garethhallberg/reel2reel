import Foundation

/// The same rules apply to shuffled candidates, model rankings and the final
/// model sequence. Keep the model's order where the credits allow it.
enum ReelOrder {
    struct Candidate {
        let index: Int
        let length: Double
        let credits: Set<String>
        let recording: String

        init(_ index: Int, artist: String, title: String, duration: Double) {
            self.index = index
            length = duration
            credits = ReelOrder.credits(artist)
            let name = TagNormaliser.trackTitle(title).lowercased()
            recording = credits.sorted().joined(separator: "\u{1F}") + "\u{1E}" +
                (name.isEmpty ? "#\(index)" : name)
        }
    }

    static func credits(_ artist: String) -> Set<String> {
        let split = artist.replacingOccurrences(
            of: #"(?i)\s+(?:&|and|with|feat\.?|ft\.?|featuring|vs\.?)\s+|\s*;\s*"#,
            with: ";", options: .regularExpression)
        return Set(split.split(separator: ";").map { ReelRecipe.artistKey(String($0)) }
            .filter { !$0.isEmpty && $0 != "unknown artist" })
    }

    static func arrange(_ candidates: [Candidate], minutes: Int, balance: Bool = true) -> [Int] {
        var remaining = minutes > 0 ? Double(minutes * 60) : .infinity
        var seen = Set<String>()
        var pending = candidates.filter {
            $0.length.isFinite && $0.length > 0 && $0.length <= remaining && seen.insert($0.recording).inserted
        }
        var uses: [String: Int] = [:]
        var last: [String: Int] = [:]
        var order: [Candidate] = []
        while !pending.isEmpty && !Task.isCancelled {
            var best: Int?
            var bestScore = Int.max
            for i in pending.indices {
                let item = pending[i]
                guard item.length <= remaining else { continue }
                var penalty = 0
                var count = 0
                for artist in item.credits {
                    count = max(count, uses[artist, default: 0])
                    if let previous = last[artist] {
                        penalty = max(penalty, 4 - (order.count - previous))
                    }
                }
                guard minutes == 0 || count < 3 else { continue }
                // Prefer a fresh performer, then the longest gap, then the input rank.
                let score = penalty * 10 + (balance ? min(count, 9) : 0)
                if score < bestScore {
                    best = i
                    bestScore = score
                    if score == 0 { break }
                }
            }
            guard let best else { break }
            let next = pending.remove(at: best)
            for artist in next.credits {
                uses[artist, default: 0] += 1
                last[artist] = order.count
            }
            remaining -= next.length
            order.append(next)
        }
        // Once the rarer artists are exhausted, a run of duets can still
        // collect at the end. Insert the later credit into an earlier gap.
        var spaced: [Candidate] = []
        for item in order {
            if Task.isCancelled { return [] }
            var slot = spaced.count
            let gap = spaced.suffix(3).reversed().prefix { $0.credits.isDisjoint(with: item.credits) }.count
            if gap < min(3, spaced.count) && spaced.count > 1 {
                for wanted in stride(from: 3, through: gap + 1, by: -1) {
                    if let index = (1..<spaced.count).reversed().first(where: { i in
                        let window = max(0, i-wanted)..<min(spaced.count, i+wanted)
                        return spaced[window].allSatisfy { $0.credits.isDisjoint(with: item.credits) }
                    }) {
                        slot = index
                        break
                    }
                }
            }
            spaced.insert(item, at: slot)
        }
        return spaced.map(\.index)
    }
}
