import SwiftData
import SwiftUI

enum SmartKind: String, CaseIterable, Codable, Sendable {
    case c60 = "C60"
    case singles = "The Forgotten 45s"
    case friends = "Artist & Friends"
    case garage = "Friday Night Garage"
}

struct ReelRecipe: Equatable, Codable, Sendable {
    var kind: SmartKind = .singles
    var artists = ""
    var artistNames: [String] {
        artists.split(separator: ";").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func artistKey(_ name: String) -> String {
        let key = Garage.normalise(TagNormaliser.artistName(name).replacingOccurrences(of: "&", with: " and "))
        return key.hasPrefix("the ") ? String(key.dropFirst(4)) : key
    }

    var genre = ""
    var decade: Int?
    var minutes = 45

    struct Song: Sendable {
        let album: LibraryGrouping.AlbumKey
        let artist: String
        let genre: String?
        let year: Int?
        let duration: Double
        var title = ""
    }

    func select(_ songs: [Song]) throws -> [Int] {
        var candidates: [Int] = []
        switch kind {
        case .friends:
            let wanted = Set(artistNames.map(Self.artistKey)).subtracting([""])
            for i in songs.indices {
                try Task.checkCancellation()
                if wanted.contains(Self.artistKey(songs[i].artist)) ||
                    !ReelOrder.credits(songs[i].artist).isDisjoint(with: wanted) {
                    candidates.append(i)
                }
            }
        case .c60, .singles:
            var counts: [LibraryGrouping.AlbumKey: Int] = [:]
            for song in songs where kind == .singles {
                try Task.checkCancellation()
                counts[song.album, default: 0] += 1
            }
            let terms = genre.split(separator: ",").compactMap { TagNormaliser.clean(String($0)) }
            candidates = songs.indices.filter { i in
                let song = songs[i]
                guard kind == .c60 || counts[song.album] == 1 else { return false }
                if let decade, !(decade..<(decade + 10)).contains(song.year ?? 0) { return false }
                return terms.isEmpty || terms.contains { song.genre?.localizedStandardContains($0) == true }
            }
        case .garage:
            let aliases = genre.split(separator: ",").map { Garage.normalise(String($0)) }.filter { !$0.isEmpty }
            for i in songs.indices {
                try Task.checkCancellation()
                if Garage.matches(songs[i], decade: decade, aliases: aliases) { candidates.append(i) }
            }
        }
        candidates.shuffle()
        if let seed = artistNames.first.map(Self.artistKey),
           let first = candidates.firstIndex(where: { Self.artistKey(songs[$0].artist) == seed && songs[$0].duration > 0 }) {
            candidates.swapAt(0, first)
        }
        let pool = try candidates.map { i in
            try Task.checkCancellation()
            let song = songs[i]
            return ReelOrder.Candidate(i, artist: song.artist, title: song.title, duration: song.duration)
        }
        return ReelOrder.arrange(pool, minutes: kind == .c60 ? 60 : minutes)
    }

    nonisolated func curate(in container: ModelContainer, prompt: String,
                            progress: Curator.Progress) async throws -> (Curator.SetList, [PersistentIdentifier]) {
        let context = ModelContext(container)
        let tracks = try context.fetch(FetchDescriptor<Track>()).filter(\.hasDuration)
        let ids = tracks.map(\.persistentModelID)
        let records = try tracks.map { track in
            try Task.checkCancellation()
            return Curator.Record(artist: track.artist, title: track.title, album: track.album,
                                  genre: track.genre ?? "", year: track.year, duration: track.duration)
        }
        let plan = try await Curator.curate(records, prompt: prompt, minutes: minutes, progress: progress)
        return (plan, plan.order.map { ids[$0] })
    }

    struct Selection: Sendable {
        let ids: [PersistentIdentifier]
        let missingTags: Int
    }

    // Use a private context on the background executor. Only identifiers cross back.
    nonisolated func generate(in container: ModelContainer) async throws -> Selection {
        let context = ModelContext(container)
        let tracks = try context.fetch(FetchDescriptor<Track>())
        let songs = try tracks.map { track in
            try Task.checkCancellation()
            return Song(album: .init(title: track.album, artist: track.shelfArtist), artist: track.artist,
                        genre: track.genre, year: track.year, duration: track.duration, title: track.title)
        }
        let ids = try select(songs).map { tracks[$0].persistentModelID }
        let missing = songs.lazy.filter { $0.genre == nil || $0.year == nil }.count
        return Selection(ids: ids, missingTags: missing)
    }
}

@MainActor @Observable
final class SmartDraft {
    var stage = ""
    var note: String?
    var prompt = "Tom Waits and friends for a rainy Sunday"
    var open = false
    var missingTags = 0

    func choose(_ kind: SmartKind) {
        open = true
        guard recipe.kind != kind else { return }
        job?.cancel()
        job = nil
        note = nil
        ids = []
        message = nil
        result = nil
        recipe = ReelRecipe(kind: kind, decade: kind == .garage ? 1960 : nil, minutes: kind == .c60 ? 60 : 45)
    }

    var recipe = ReelRecipe()
    var result: ReelRecipe?
    var ids: [PersistentIdentifier] = []
    var message: String?
    var job: Task<Void, Never>?
    var started: Bool { result != nil || job != nil }

    func suggest(container: ModelContainer) {
        guard job == nil else { return }
        message = nil
        stage = "Reading your library…"
        job = Task { [prompt, request = recipe] in
            do {
                let (plan, selection) = try await request.curate(in: container, prompt: prompt) { stage in
                    await MainActor.run {
                        if !Task.isCancelled { self.stage = stage }
                    }
                }
                try Task.checkCancellation()
                recipe.artists = plan.artists.joined(separator: "; ")
                ids = selection
                note = plan.note
                result = recipe
                job = nil
            } catch {
                guard !Task.isCancelled else { return }
                message = (error as? Ollama.Failure ?? .unavailable).localizedDescription
                job = nil
            }
        }
    }

    func make(container: ModelContainer) {
        job?.cancel()
        message = nil
        stage = "Checking the album shelf…"
        job = Task { [recipe] in
            defer { if !Task.isCancelled { job = nil } }
            do {
                let selection = try await recipe.generate(in: container)
                try Task.checkCancellation()
                note = nil
                ids = selection.ids
                missingTags = selection.missingTags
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
            HStack {
                Text("SMART REEL  /  \(draft.recipe.kind.rawValue)")
                    .font(.panel(16, weight: .bold)).foregroundStyle(Palette.amber)
                Spacer()
                RecipeControls(draft: draft)
            }
            if draft.recipe.kind == .friends {
                HStack {
                    TextField("Describe a sound or name an artist", text: $draft.prompt)
                        .onSubmit { draft.suggest(container: context.container) }
                    Button("ASK GEMMA") { draft.suggest(container: context.container) }
                        .buttonStyle(PanelKeyStyle(finish: .amber, height: 30)).frame(width: 120)
                        .help("Gemma on this Mac reads your description, artist names and track tags. No files or audio are sent.")
                }
                .disabled(draft.job != nil)
            } else if draft.recipe.kind == .c60 {
                Text("One hour of whole songs from your library. Leave the filters open for a surprise.")
                    .foregroundStyle(Palette.glassDim)
            } else if draft.recipe.kind == .garage {
                Text("Garage rock and punk from all albums. Add extra genres separated by commas.")
                    .foregroundStyle(Palette.glassDim)
            } else {
                Text("Albums with just one track in your library. Leave genre blank to include untagged tracks.")
                .foregroundStyle(Palette.glassDim)
            }
            HStack {
                if draft.recipe.kind == .friends {
                    TextField("Artists separated by semicolons", text: $draft.recipe.artists)
                        .help("Edit suggestions or enter artists manually, separated by semicolons")
                        .disabled(draft.job != nil)
                } else {
                    TextField(draft.recipe.kind == .garage ? "Extra genres, e.g. Surf" : "Any genre", text: $draft.recipe.genre)
                        .onSubmit { draft.make(container: context.container) }
                    Picker("Decade", selection: $draft.recipe.decade) {
                        Text("Any decade").tag(Int?.none)
                        ForEach(Array(stride(from: 2020, through: 1900, by: -10)), id: \.self) { year in
                            Text(String(year) + "s").tag(Optional(year))
                        }
                    }.labelsHidden().frame(width: 130)
                }
                if draft.recipe.kind == .c60 || draft.job != nil {
                    Text(draft.recipe.kind == .c60 ? "C60 · 60 MIN" : draft.recipe.minutes == 0 ? "ALL TRACKS" : "UP TO \(draft.recipe.minutes) MIN").font(.panel(12, weight: .bold))
                        .foregroundStyle(Palette.amberText).frame(width: 115)
                } else {
                    Picker("Length", selection: $draft.recipe.minutes) {
                        ForEach([30,45,60,90,0], id: \.self) { length in
                            Text(length == 0 ? "All tracks" : "Up to \(length) min").tag(length)
                        }
                    }.labelsHidden().frame(width: 140).disabled(draft.job != nil)
                }
                if let job = draft.job {
                    Button("CANCEL") { job.cancel(); draft.job = nil }
                        .buttonStyle(PanelKeyStyle(finish: .dark, height: 30)).frame(width: 120)
                } else {
                    Button(draft.result == draft.recipe ? "RESHUFFLE" : "MAKE REEL") {
                        draft.make(container: context.container)
                    }.buttonStyle(PanelKeyStyle(finish: .amber, height: 30)).frame(width: 120)
                    .disabled(draft.recipe.kind == .friends && draft.recipe.artistNames.isEmpty)
                }
            }
            if draft.job != nil {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small).tint(Palette.amber)
                    Text(draft.stage).foregroundStyle(Palette.glassText)
                }
            } else if let message = draft.message {
                Text(message).foregroundStyle(Palette.amber)
            }
            if draft.job == nil && draft.result == draft.recipe {
                if draft.recipe.kind == .garage || draft.recipe.kind == .c60 {
                    HStack {
                        Text("\(draft.missingTags) library tracks lack a year or genre.")
                            .font(.caption).foregroundStyle(Palette.glassDim)
                        if draft.recipe.decade != nil {
                            Button("Try all decades") {
                                draft.recipe.decade = nil
                                draft.make(container: context.container)
                            }.foregroundStyle(Palette.amber).buttonStyle(.plain)
                        }
                    }
                }
                preview
            }
            if draft.result != draft.recipe || draft.job != nil { Spacer(minLength: 0) }
        }
        .environment(\.colorScheme, .dark)
        .tint(Palette.amber)
    }

    @ViewBuilder private var preview: some View {
        let tracks = draft.ids.compactMap { context.model(for: $0) as? Track }
        if draft.recipe.kind == .friends {
            let used = Set(tracks.map { ReelRecipe.artistKey($0.artist) })
            let absent = draft.recipe.artistNames.filter { !used.contains(ReelRecipe.artistKey($0)) }
            Text(absent.isEmpty ? "All suggested artists included." : "Not on this reel · " + absent.joined(separator: ", "))
                .lineLimit(1).font(.caption).foregroundStyle(Palette.glassDim)
                .help(absent.joined(separator: ", "))
        }
        if tracks.isEmpty && draft.recipe.kind == .friends {
            Text("No timed tracks fit. Edit the artists or try All tracks.").foregroundStyle(Palette.glassText)
        } else if tracks.isEmpty {
            Text("No tracks with known lengths fit. Try any decade or change the genre.")
                .foregroundStyle(Palette.glassText)
        } else {
            let total = tracks.reduce(0) { $0 + $1.duration }
            HStack {
                Text("\(tracks.count) tracks  ·  \(total.clockString)")
                    .font(.panel(13)).foregroundStyle(Palette.glassText)
                Spacer()
                Button("PLAY") { player.play(tracks[0], in: tracks) }
                    .buttonStyle(PanelKeyStyle(finish: .silver, height: 30)).frame(width: 90)
                Button("KEEP THIS REEL") {
                    let name = draft.recipe.kind == .friends ? tracks[0].artist + " & Friends" : draft.recipe.kind.rawValue
                    let reel = Playlist(name: name)
                    context.insert(reel)
                    reel.sleeveNote = draft.note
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
                    if draft.recipe.minutes > 0 && Double(draft.recipe.minutes * 60) - total > 300 {
                        Text("Short set · Try wider filters or more artists. Timed reels allow three appearances per performer.")
                            .font(.caption).foregroundStyle(Palette.amberText)
                    }
                    if let note = draft.note {
                        Text(note).font(.callout.italic()).foregroundStyle(Palette.glassText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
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
