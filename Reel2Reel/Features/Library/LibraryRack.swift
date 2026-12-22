import SwiftData
import SwiftUI

enum LibrarySection: String, CaseIterable, Identifiable {
    case tracks, artists, albums, reels
    var id: Self { self }
    var title: String { rawValue.uppercased() }
}

/// The rack unit under the deck: search slot, section buttons and the glass display.
struct LibraryRack: View {
    /// Fetches at most one track: enough to know whether the shelf is empty.
    private static var anyTrack: FetchDescriptor<Track> {
        var descriptor = FetchDescriptor<Track>()
        descriptor.fetchLimit = 1
        return descriptor
    }

    @Query(LibraryRack.anyTrack) private var probe: [Track]
    @State private var section: LibrarySection = .tracks
    @Environment(LibraryController.self) private var library
    @State private var draft = SmartDraft()
    @State private var search = ""

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            controls
                .environment(\.colorScheme, .dark)
                .frame(width: 250)
            GlassDisplay {
                if probe.isEmpty {
                    EmptyLibraryView()
                } else {
                    switch section {
                    case .tracks: TracksView(search: search)
                    case .artists: ArtistsView(search: search)
                    case .albums: AlbumsView(search: search)
                    case .reels: ReelsView(draft: draft)
                    }
                }
            }
        }
        .padding(.horizontal, 56)
        .padding(.top, 26)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: library.isScanning) { _, scanning in
            if scanning && draft.started {
                draft.job?.cancel()
                draft.job = nil
                draft.result = nil
                draft.ids = []
                draft.message = "Library changed. Make a fresh reel after the scan."
            }
        }
        .background(AnodisedPanel())
        .overlay(alignment: .leading) { rackEar }
        .overlay(alignment: .trailing) { rackEar }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                EngravedLabel("SEARCH", dark: true)
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Palette.amber)
                    TextField("Search", text: $search, prompt: Text("Tracks, artists, albums").foregroundColor(Palette.glassDim))
                        .textFieldStyle(.plain)
                        .font(.panel(13))
                        .foregroundStyle(Palette.glassText)
                    if !search.isEmpty {
                        Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.glassDim)
                            .accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 4).fill(LinearGradient(colors: [Color(white: 0.05), Color(white: 0.1)], startPoint: .top, endPoint: .bottom)))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.black, lineWidth: 2).blur(radius: 2))
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                ForEach(LibrarySection.allCases) { item in
                    Button(item.title) { section = item }
                        .buttonStyle(RackButtonStyle(lit: section == item))
                        .accessibilityAddTraits(section == item ? .isSelected : [])
                }
            }

            FolderStatusView()
        }
    }

    private var rackEar: some View {
        VStack {
            Screw(rotation: 15, size: 14)
            Spacer()
            Screw(rotation: 80, size: 14)
        }
        .padding(.vertical, 22)
        .frame(width: 40)
        .overlay(alignment: .trailing) { Rectangle().fill(.black).frame(width: 1) }
    }
}

/// Folder and scan status, with keys to add a folder or rescan.
struct FolderStatusView: View {
    @Environment(LibraryController.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if library.isScanning {
                EngravedLabel(library.scanTotal > 0 ? "SPOOLING \(library.scannedCount) / \(library.scanTotal)" : "LOOKING FOR MUSIC…", dark: true)
                ProgressView(value: library.scanFraction)
                    .tint(Palette.amber)
            } else if let summary = library.lastSummary {
                EngravedLabel("\(summary.total) FILES · \(library.folders.count) FOLDER\(library.folders.count == 1 ? "" : "S")", size: 9, dark: true)
            }
            HStack(spacing: 10) {
                Button("+ FOLDER") { library.isPickingFolder = true }
                    .buttonStyle(PanelKeyStyle(finish: .amber, height: 34))
                Button("RESCAN") { Task { await library.rescan() } }
                    .buttonStyle(PanelKeyStyle(finish: .dark, height: 34))
                    .disabled(library.isScanning || library.folders.isEmpty)
            }
        }
    }
}

struct EmptyLibraryView: View {
    @Environment(LibraryController.self) private var library

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "recordingtape")
                .font(.system(size: 44))
                .foregroundStyle(Palette.amber)
            Text(library.isScanning ? "Spooling your music onto the shelf…" : "No tapes on the shelf yet")
                .font(.title3)
                .foregroundStyle(Palette.glassText)
            Text("Choose the folder that holds your MP3, WAV and OGG files. Reel2Reel reads it and never changes your files.")
                .font(.callout)
                .foregroundStyle(Palette.glassDim)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            if !library.isScanning {
                Button("CHOOSE MUSIC FOLDER") { library.isPickingFolder = true }
                    .buttonStyle(PanelKeyStyle(finish: .amber))
                    .frame(width: 240)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
