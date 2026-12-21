import SwiftData
import SwiftUI

struct Forgotten45s: Equatable, Sendable {
    var genre = ""
    var decade: Int?
    var minutes = 45

    struct Song: Sendable {
        let album: LibraryGrouping.AlbumKey
        let artist: String
        let genre: String?
        let year: Int?
        let duration: Double
    }

    func select(_ songs: [Song]) throws -> [Int] {
        var counts: [LibraryGrouping.AlbumKey: Int] = [:]
        for song in songs {
            try Task.checkCancellation()
            counts[song.album, default: 0] += 1
        }
        let term = genre.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = songs.indices.filter { i in
            let song = songs[i]
            guard counts[song.album] == 1 else { return false }
            if let decade, !(decade..<(decade + 10)).contains(song.year ?? 0) { return false }
            return term.isEmpty || song.genre?.localizedStandardContains(term) == true
        }.shuffled()
        var remaining = Double(minutes * 60)
        var order: [Int] = []
        var groups = Dictionary(grouping: candidates) { songs[$0].artist }
        var artists = Array(groups.keys).shuffled()
        while let artist = artists.last {
            try Task.checkCancellation()
            let i = groups[artist]!.removeLast()
            if groups[artist]!.isEmpty {
                artists.removeLast()
            } else if artists.count > 1 {
                artists.swapAt(artists.count - 1, Int.random(in: 0..<(artists.count - 1)))
            }
            let length = max(0, songs[i].duration)
            if minutes > 0 && length > remaining { continue }
            order.append(i)
            remaining -= length
            if minutes > 0 && remaining <= 0 { break }
        }
        return order
    }

    // Use a private context on the background executor. Only identifiers cross back.
    nonisolated func generate(in container: ModelContainer) async throws -> [PersistentIdentifier] {
        let context = ModelContext(container)
        let tracks = try context.fetch(FetchDescriptor<Track>())
        let songs = try tracks.map { track in
            try Task.checkCancellation()
            return Song(album: .init(title: track.album, artist: track.shelfArtist), artist: track.artist,
                        genre: track.genre, year: track.year, duration: track.duration)
        }
        return try select(songs).map { tracks[$0].persistentModelID }
    }
}

@MainActor @Observable
final class SmartDraft {
    var open = false
    var recipe = Forgotten45s()
    var result: Forgotten45s?
    var ids: [PersistentIdentifier] = []
    var message: String?
    var job: Task<Void, Never>?
    var started: Bool { result != nil || job != nil }

    func make(container: ModelContainer) {
        job?.cancel()
        message = nil
        job = Task { [recipe] in
            defer { if !Task.isCancelled { job = nil } }
            do {
                let selection = try await recipe.generate(in: container)
                try Task.checkCancellation()
                ids = selection
                result = recipe
            } catch {
                if !Task.isCancelled { message = error.localizedDescription }
            }
        }
    }
}

struct SmartReelView: View {
    @Bindable var draft: SmartDraft
    var kept: (Playlist) -> Void
    @Environment(\.modelContext) private var context
    @Environment(PlayerEngine.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SMART REEL  /  The Forgotten 45s").font(.panel(16, weight: .bold)).foregroundStyle(Palette.amber)
            Text("Albums with just one track in your library. Leave genre blank to include untagged tracks.")
                .foregroundStyle(Palette.glassDim)
            HStack {
                TextField("Any genre", text: $draft.recipe.genre)
                    .onSubmit { draft.make(container: context.container) }
                Picker("Decade", selection: $draft.recipe.decade) {
                    Text("Any decade").tag(Int?.none)
                    ForEach(Array(stride(from: 2020, through: 1900, by: -10)), id: \.self) { year in
                        Text(String(year) + "s").tag(Optional(year))
                    }
                }.labelsHidden().frame(width: 130)
                Picker("Length", selection: $draft.recipe.minutes) {
                    ForEach([30,45,60,90,0], id: \.self) { length in
                        Text(length == 0 ? "All tracks" : "Up to \(length) min").tag(length)
                    }
                }.labelsHidden().frame(width: 140)
                if let job = draft.job {
                    Button("CANCEL") { job.cancel(); draft.job = nil }
                        .buttonStyle(PanelKeyStyle(finish: .dark, height: 30)).frame(width: 120)
                } else {
                    Button(draft.result == draft.recipe ? "RESHUFFLE" : "MAKE REEL") {
                        draft.make(container: context.container)
                    }.buttonStyle(PanelKeyStyle(finish: .amber, height: 30)).frame(width: 120)
                }
            }
            if draft.job != nil {
                ProgressView("Checking the album shelf…")
            } else if let message = draft.message {
                Text(message).foregroundStyle(Palette.amber)
            } else if draft.result == draft.recipe {
                preview
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var preview: some View {
        let tracks = draft.ids.compactMap { context.model(for: $0) as? Track }
        if tracks.isEmpty {
            Text("No matches. Try any decade, clear the genre or choose All tracks.")
                .foregroundStyle(Palette.glassText)
        } else {
            HStack {
                Text("\(tracks.count) tracks  ·  \(tracks.reduce(0) { $0 + $1.duration }.clockString)")
                    .font(.panel(13)).foregroundStyle(Palette.glassText)
                Spacer()
                Button("PLAY") { player.play(tracks[0], in: tracks) }
                    .buttonStyle(PanelKeyStyle(finish: .silver, height: 30)).frame(width: 90)
                Button("KEEP THIS REEL") {
                    let reel = Playlist(name: "The Forgotten 45s")
                    context.insert(reel)
                    reel.append(tracks)
                    do {
                        try context.save()
                        kept(reel)
                    } catch {
                        context.delete(reel)
                        draft.message = error.localizedDescription
                    }
                }.buttonStyle(PanelKeyStyle(finish: .silver, height: 30)).frame(width: 160)
            }
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(tracks) { track in
                        HStack {
                            Text(track.title).foregroundStyle(Palette.glassText)
                            Text(track.artist).foregroundStyle(Palette.glassDim)
                            Spacer()
                            Text(track.duration.clockString).foregroundStyle(Palette.amber)
                        }.lineLimit(1).contentShape(Rectangle())
                        .onTapGesture(count: 2) { player.play(track, in: tracks) }
                    }
                }
            }
        }
    }
}
