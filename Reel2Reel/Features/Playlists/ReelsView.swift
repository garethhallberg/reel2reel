import SwiftData
import SwiftUI

/// Playlists ("reels"): a shelf of labelled spines on the left, the open reel on the right.
struct ReelsView: View {
    let draft: SmartDraft
    @Environment(LibraryController.self) private var library
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Playlist.createdAt) private var reels: [Playlist]
    @State private var selection: PersistentIdentifier?

    var body: some View {
        let current = reels.first { $0.persistentModelID == selection } ?? reels.first

        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Button("+ SPOOL A NEW REEL") { newReel() }
                    .buttonStyle(PanelKeyStyle(finish: .amber, height: 36))
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(SmartKind.allCases, id: \.self) { kind in
                            Button(kind.rawValue.uppercased()) {
                                draft.choose(kind)
                                if kind != .friends && !draft.started && !library.isScanning {
                                    draft.make(container: modelContext.container)
                                }
                            }
                            .buttonStyle(RackButtonStyle(lit: draft.open && draft.recipe.kind == kind))
                        }
                        Divider().background(Palette.rackLabel)
                        ForEach(reels) { reel in
                            Button { draft.open = false; selection = reel.persistentModelID } label: {
                                ReelSpine(name: reel.name, count: reel.entries.count,
                                          isOpen: !draft.open && reel.persistentModelID == current?.persistentModelID)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .frame(width: 230)

            if draft.open && library.isScanning {
                Text("Checking the library. Make a reel when the scan finishes.")
                    .foregroundStyle(Palette.glassDim)
            } else if draft.open {
                SmartReelView(draft: draft) { reel in
                    selection = reel.persistentModelID
                    draft.open = false
                }
            } else if let current {
                ReelEditor(reel: current, onDelete: { delete(current) })
            } else {
                VStack(spacing: 10) {
                    Text("No reels yet").font(.title3).foregroundStyle(Palette.glassText)
                    Text("Spool a new reel, then right-click any track and choose Add to Reel.")
                        .foregroundStyle(Palette.glassDim)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func newReel() {
        draft.open = false
        let reel = Playlist(name: "New reel \(reels.count + 1)")
        modelContext.insert(reel)
        selection = reel.persistentModelID
    }

    private func delete(_ reel: Playlist) {
        selection = nil
        modelContext.delete(reel)
    }
}

/// The spine of a tape box, with a typed label.
struct ReelSpine: View {
    let name: String
    let count: Int
    let isOpen: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(name)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0.16, green: 0.13, blue: 0.09))
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Palette.paper)
            Spacer()
            Text("\(count)").font(.panel(10)).foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 8)
        .frame(height: 40)
        .background(LinearGradient(colors: [Color(red: 0.55, green: 0.19, blue: 0.13), Color(red: 0.42, green: 0.14, blue: 0.1)],
                                   startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(isOpen ? Palette.amber : .clear, lineWidth: 2))
        .shadow(color: .black.opacity(0.6), radius: isOpen ? 8 : 3, y: isOpen ? 6 : 2)
        .offset(x: isOpen ? 8 : 0)
        .animation(.spring(duration: 0.25), value: isOpen)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}

/// An open reel: label, running time, a reel that fills as you add tracks, and the track card.
struct ReelEditor: View {
    @Bindable var reel: Playlist
    @State private var showingSleeve = false
    @State private var analysing: Track?
    var onDelete: () -> Void
    @Environment(PlayerEngine.self) private var player

    /// One side of a 7" reel at 7½ ips: about 45 minutes. Only used to draw the reel filling up.
    private static let sideLength: TimeInterval = 45 * 60

    var body: some View {
        let tracks = reel.tracks.filter(\.hasDuration)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 18) {
                Button { showingSleeve = true } label: {
                    if let design = reel.sleeve {
                        SleeveCover(design: design, label: reel.name, number: reel.catalogueNumber)
                            .scaleEffect(0.25).frame(width: 120, height: 120)
                    } else {
                        VStack(spacing: 4) {
                            ReelView(packFraction: min(1, reel.totalDuration / Self.sideLength), angle: .zero)
                                .frame(width: 94, height: 94)
                            Text("MAKE SLEEVE").font(.panel(12, weight: .bold)).foregroundStyle(Palette.amber)
                        }.frame(width: 120, height: 120)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open sleeve designer")
                .sheet(isPresented: $showingSleeve) { SleeveEditor(reel: reel) }
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Reel label", text: $reel.name)
                        .textFieldStyle(.plain)
                        .font(.panel(17, weight: .semibold))
                        .tracking(3)
                        .foregroundStyle(Color(red: 0.96, green: 0.95, blue: 0.92))
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .background(Color(white: 0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 2))
                        .accessibilityLabel("Reel name")
                    HStack(spacing: 12) {
                        TapeCounter(time: reel.totalDuration, digitSize: 22)
                        if tracks.count < reel.entries.count {
                            Text("\(reel.entries.count - tracks.count) skipped").font(.caption)
                                .foregroundStyle(Palette.amber).help("Tracks with no known duration are skipped.")
                        } else {
                            Text("running time").font(.caption).foregroundStyle(Palette.glassDim)
                        }
                        Spacer()
                        Button("LOAD & PLAY") {
                            if let first = tracks.first { player.play(first, in: tracks) }
                        }
                        .buttonStyle(PanelKeyStyle(finish: .silver, height: 34))
                        .frame(width: 140)
                        .disabled(tracks.isEmpty)
                        Button("DELETE", role: .destructive, action: onDelete)
                            .buttonStyle(PanelKeyStyle(finish: .dark, height: 34))
                            .frame(width: 100)
                    }
                }
            }

            List {
                ForEach(reel.orderedEntries) { entry in
                    if let track = entry.track {
                        HStack {
                            Text(track.title).foregroundStyle(Color(red: 0.16, green: 0.13, blue: 0.09))
                            Text("— \(track.artist)").foregroundStyle(Color(red: 0.42, green: 0.36, blue: 0.29))
                            Spacer()
                            Text(track.hasDuration ? track.duration.clockString : "Skipped")
                        }
                        .font(.system(size: 14, design: .monospaced))
                        .lineLimit(1)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { if track.hasDuration { player.play(track, in: tracks) } }
                        .contextMenu { Button("Analyse Track") { analysing = track } }
                        .listRowBackground(Color.clear)
                    }
                }
                .onMove { reel.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { reel.remove(atOffsets: $0) }
            }
            .sheet(item: $analysing) { AnalysisSheet(track: $0) }
            .scrollContentBackground(.hidden)
            .background(Palette.paper)
            .clipShape(RoundedRectangle(cornerRadius: 2))
            .overlay {
                if reel.entries.isEmpty {
                    Text("Empty reel. Right-click a track and choose Add to Reel.")
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundStyle(Color(red: 0.42, green: 0.36, blue: 0.29))
                }
            }
            .shadow(color: .black.opacity(0.45), radius: 4, y: 3)
        }
    }
}

/// Context-menu submenu for filing tracks onto a reel.
struct AddToReelMenu: View {
    let tracks: [Track]
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Playlist.createdAt) private var reels: [Playlist]

    var body: some View {
        Menu("Add to Reel") {
            ForEach(reels) { reel in
                Button(reel.name) { reel.append(tracks) }
            }
            if !reels.isEmpty { Divider() }
            Button("New Reel") {
                let reel = Playlist(name: tracks.first.map { "\($0.artist) reel" } ?? "New reel")
                modelContext.insert(reel)
                reel.append(tracks)
            }
        }
    }
}
