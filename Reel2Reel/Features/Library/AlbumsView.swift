import SwiftData
import SwiftUI

/// Albums as tape boxes on a shelf. Pick one to see its tracks.
struct AlbumsView: View {
    @Query(sort: [SortDescriptor(\Track.album), SortDescriptor(\Track.discNumber), SortDescriptor(\Track.trackNumber)])
    private var tracks: [Track]
    let search: String
    @State private var open: AlbumSummary?

    init(search: String) {
        self.search = search
    }

    var body: some View {
        if let open {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button { self.open = nil } label: { Label("SHELF", systemImage: "chevron.left") }
                        .buttonStyle(PanelKeyStyle(finish: .dark, height: 30))
                        .frame(width: 110)
                    Text(open.title).font(.title3.weight(.semibold)).foregroundStyle(Palette.glassText)
                    Text("· \(open.artist)").foregroundStyle(Palette.glassDim)
                }
                SortableTrackList(tracks: tracks.filter { $0.album == open.title && $0.shelfArtist == open.artist },
                                  showsAlbum: false)
            }
        } else {
            let albums = LibraryGrouping.albums(tracks.map { LibraryGrouping.AlbumInput(title: $0.album, artist: $0.shelfArtist, year: $0.year) })
                .filter { search.isEmpty || $0.title.localizedStandardContains(search) || $0.artist.localizedStandardContains(search) }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 132, maximum: 160), spacing: 22)], spacing: 22) {
                    ForEach(albums) { album in
                        Button { open = album } label: { TapeBox(album: album) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(album.title) by \(album.artist)")
                    }
                }
                .padding(.vertical, 12)
            }
        }
    }
}

/// A cardboard tape box with a typed label. Its colour comes from the album name.
struct TapeBox: View {
    let album: AlbumSummary
    @State private var hovering = false

    private var colour: Color {
        let palette: [Color] = [
            Color(red: 0.48, green: 0.18, blue: 0.13), Color(red: 0.14, green: 0.25, blue: 0.35),
            Color(red: 0.24, green: 0.35, blue: 0.18), Color(red: 0.42, green: 0.33, blue: 0.13),
            Color(red: 0.30, green: 0.20, blue: 0.33), Color(red: 0.17, green: 0.17, blue: 0.19),
        ]
        let hash = album.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return palette[hash % palette.count]
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text("STUDIO MASTER · 7\"")
                .font(.system(size: 9, design: .serif))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.8))
            Spacer()
            VStack(alignment: .leading, spacing: 2) {
                Text(album.title).font(.system(size: 13, weight: .semibold, design: .monospaced)).lineLimit(2)
                Text(album.artist).font(.system(size: 11, design: .monospaced)).lineLimit(1)
            }
            .foregroundStyle(Color(red: 0.16, green: 0.13, blue: 0.09))
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.paper)
            .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
            .rotationEffect(.degrees(-1))
            Spacer()
            Text("\(album.trackCount) TRACKS\(album.year.map { " · \($0)" } ?? "")")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(12)
        .frame(height: 190)
        .background {
            colour
                .overlay(LinearGradient(colors: [.white.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center))
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.25)], startPoint: .center, endPoint: .bottom))
        }
        .overlay(alignment: .trailing) {
            colour.brightness(-0.25).frame(width: 10)
        }
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .shadow(color: .black.opacity(hovering ? 0.75 : 0.6), radius: hovering ? 14 : 6, y: hovering ? 16 : 6)
        .offset(y: hovering ? -8 : 0)
        .animation(.spring(duration: 0.25), value: hovering)
        .onHover { hovering = $0 }
    }
}
