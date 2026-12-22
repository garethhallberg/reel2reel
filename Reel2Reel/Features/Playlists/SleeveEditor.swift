import SwiftUI
import SwiftData

extension Playlist {
    var sleeve: SleeveDesign? {
        guard let sleeveData else { return nil }
        return try? SleeveDesign.decode(sleeveData)
    }

    var catalogueNumber: String {
        "R2R–" + String(Int(createdAt.timeIntervalSince1970) % 100000).suffix(5)
    }
}

enum SleevePages {
    static let capacity = 16

    static func range(page: Int, count: Int) -> Range<Int> {
        let last = max(0, count - 1) / capacity
        let start = min(max(page, 0), last) * capacity
        return start..<min(start + capacity, count)
    }
}

struct SleeveEditor: View {
    let reel: Playlist
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var proposal: SleeveDesign?
    @State private var back = false
    @State private var page = 0
    @State private var job: Task<Void, Never>?
    @State private var message: String?

    var body: some View {
        let design = proposal ?? reel.sleeve
        VStack(spacing: 16) {
            if let design {
                if back {
                    reverse(design)
                } else {
                    SleeveCover(design: design, label: reel.name, number: reel.catalogueNumber)
                }
            } else {
                VStack(spacing: 16) {
                    ReelView(packFraction: 0.68, angle: .zero).frame(width: 172, height: 172)
                    Text(reel.name).font(.title.bold()).lineLimit(2)
                    Text("Ask local Gemma to name the cover and choose its colours and pattern using your reel label, notes and up to 40 track titles and artists.")
                        .multilineTextAlignment(.center).frame(width: 340)
                }
                .frame(width: 480, height: 480)
                .foregroundStyle(Palette.chassis).background(SleeveCover.paper)
            }
            if let message { Text(message).frame(width: 480) }
            HStack {
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
                if design != nil { Button(back ? "Front" : "Flip over") { back.toggle() } }
                Spacer()
                if let job {
                    ProgressView().controlSize(.small)
                    Button("Cancel") { job.cancel(); self.job = nil }
                } else {
                    Button(design == nil ? "Ask Gemma" : "Try another") { generate() }
                    if let proposal {
                        Button("Keep sleeve") {
                            let previous = reel.sleeveData
                            do {
                                reel.sleeveData = try JSONEncoder().encode(proposal)
                                try context.save()
                                dismiss()
                            } catch {
                                reel.sleeveData = previous
                                message = error.localizedDescription
                            }
                        }.keyboardShortcut(.defaultAction)
                    }
                }
            }.frame(width: 480)
        }
        .padding(22)
        .onDisappear { job?.cancel() }
    }

    private func reverse(_ design: SleeveDesign) -> some View {
        let tracks = reel.tracks.filter(\.hasDuration)
        let range = SleevePages.range(page: page, count: tracks.count)
        let current = range.lowerBound / SleevePages.capacity
        let pages = max(1, (tracks.count + SleevePages.capacity - 1) / SleevePages.capacity)
        let note = reel.sleeveNote ?? design.note
        return VStack(alignment: .leading, spacing: 6) {
            Text(design.title.uppercased()).font(.title.bold())
                .lineLimit(1).minimumScaleFactor(0.55)
            Text("\(reel.catalogueNumber)   /   \(reel.totalDuration.clockString)   /   STEREO")
                .font(.panel(12))
            Rectangle().frame(height: 2)
            Text(note).font(.system(size: 12)).italic()
                .lineLimit(4).minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, minHeight: 58, maxHeight: 58, alignment: .leading)
                .help(note)
            VStack(spacing: 0) {
                ForEach(Array(range), id: \.self) { i in
                    let track = tracks[i]
                    HStack(spacing: 7) {
                        Text(String(format: "%02d", i + 1)).font(.panel(11, weight: .bold))
                        Text("\(Text(track.title).bold())  /  \(track.artist)")
                            .font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.85)
                            .help("\(track.title) — \(track.artist)")
                        Spacer(minLength: 0)
                        Text(track.duration.clockString).font(.panel(11))
                    }
                    .frame(height: 17)
                }
            }
            Spacer(minLength: 0)
            Rectangle().frame(height: 1)
            HStack {
                if pages > 1 {
                    Button("‹ Previous") { page = current - 1 }.disabled(current == 0)
                }
                Spacer()
                Text(pages == 1 ? "\(tracks.count) TRACKS" :
                     "\(range.lowerBound + 1)–\(range.upperBound) OF \(tracks.count)   /   PAGE \(current + 1) OF \(pages)")
                    .font(.panel(11, weight: .bold))
                Spacer()
                if pages > 1 {
                    Button("Next ›") { page = current + 1 }.disabled(current + 1 == pages)
                }
            }
            .buttonStyle(.plain).font(.system(size: 12, weight: .bold))
            .frame(height: 20)
        }
        .padding(18).frame(width: 480, height: 480)
        .foregroundStyle(design.palette.colours.0).background(SleeveCover.paper)
    }

    private func generate() {
        message = nil
        let rows = reel.tracks.lazy.filter(\.hasDuration).prefix(40).map { "\($0.artist) — \($0.title)" }
        let summary = ([reel.name, reel.sleeveNote ?? ""] + Array(rows)).joined(separator: "\n")
        job = Task {
            defer { if !Task.isCancelled { job = nil } }
            do {
                let result = try await Ollama.sleeve(for: summary)
                try Task.checkCancellation()
                proposal = result
                back = false
            } catch {
                if !Task.isCancelled { message = "Couldn’t design the sleeve. Check Ollama and \(Ollama.model), then try again." }
            }
        }
    }
}
