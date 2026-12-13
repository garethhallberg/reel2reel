import SwiftData
import SwiftUI

/// Artists down the left, their tracks on the right.
struct ArtistsView: View {
    @Query(sort: [SortDescriptor(\Track.artist), SortDescriptor(\Track.album), SortDescriptor(\Track.trackNumber)])
    private var tracks: [Track]
    let search: String
    @State private var selected: String?

    init(search: String) {
        self.search = search
    }

    var body: some View {
        let artists = LibraryGrouping.artists(tracks.map(\.artist))
            .filter { search.isEmpty || $0.name.localizedStandardContains(search) }
        let current = selected ?? artists.first?.name

        HStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(artists) { artist in
                        Button { selected = artist.name } label: {
                            HStack {
                                Text(artist.name).lineLimit(1)
                                Spacer()
                                Text("\(artist.trackCount)").font(.panel(10)).foregroundStyle(Palette.glassDim)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .contentShape(Rectangle())
                            .background(current == artist.name ? Palette.amber.opacity(0.16) : .clear)
                            .foregroundStyle(current == artist.name ? Palette.amberText : Palette.glassText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(current == artist.name ? .isSelected : [])
                    }
                }
            }
            .frame(width: 240)
            .overlay(alignment: .trailing) { Rectangle().fill(Palette.glassRule).frame(width: 1) }

            SortableTrackList(tracks: tracks.filter { $0.artist == current })
                .padding(.leading, 12)
        }
        .font(.system(size: 14))
    }
}
