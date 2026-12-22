import SwiftData
import SwiftUI

/// Every track, filtered by the search slot. Double-click to play from here down.
struct TracksView: View {
    @Query private var tracks: [Track]

    init(search: String) {
        _tracks = Query(filter: Track.matching(search), sort: TrackSort.artist.descriptors)
    }

    var body: some View {
        SortableTrackList(tracks: tracks)
    }
}

/// A sortable list with its own header; used by Tracks, Artists and Albums.
struct SortableTrackList: View {
    let tracks: [Track]
    var showsAlbum = true
    @State private var sort: TrackSort?
    @State private var selection: PersistentIdentifier?
    @State private var analysing: Track?
    @Environment(PlayerEngine.self) private var player

    private var sorted: [Track] {
        switch sort {
        case nil: tracks
        case .title?: tracks.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .artist?: tracks.sorted { TagNormaliser.sortKey($0.artist) < TagNormaliser.sortKey($1.artist) }
        case .album?: tracks.sorted { $0.album.localizedStandardCompare($1.album) == .orderedAscending }
        case .duration?: tracks.sorted { $0.duration > $1.duration }
        }
    }

    var body: some View {
        let rows = sorted
        VStack(spacing: 0) {
            TrackHeader(showsAlbum: showsAlbum, sort: $sort)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.persistentModelID) { offset, track in
                        TrackRow(track: track,
                                 number: offset + 1,
                                 showsAlbum: showsAlbum,
                                 isCurrent: player.current?.persistentModelID == track.persistentModelID,
                                 isSelected: selection == track.persistentModelID)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { player.play(track, in: rows) }
                            .onTapGesture { selection = track.persistentModelID }
                            .contextMenu {
                                Button("Play") { player.play(track, in: rows) }
                                AddToReelMenu(tracks: [track])
                                Divider()
                                Button("Analyse Track") { analysing = track }
                            }
                    }
                }
            }
            .scrollIndicators(.visible)
        }
        .sheet(item: $analysing) { AnalysisSheet(track: $0) }
    }
}

struct TrackHeader: View {
    var showsAlbum: Bool
    @Binding var sort: TrackSort?

    var body: some View {
        HStack(spacing: 12) {
            Text("#").frame(width: 34, alignment: .leading)
            sortButton("TITLE", .title).frame(maxWidth: .infinity, alignment: .leading)
            sortButton("ARTIST", .artist).frame(maxWidth: .infinity, alignment: .leading)
            if showsAlbum { sortButton("ALBUM", .album).frame(maxWidth: .infinity, alignment: .leading) }
            sortButton("TIME", .duration).frame(width: 56, alignment: .leading)
            Text("FILE").frame(width: 44, alignment: .leading)
        }
        .font(.panel(10))
        .tracking(2)
        .foregroundStyle(Palette.glassDim)
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(red: 0.23, green: 0.2, blue: 0.15)).frame(height: 1) }
    }

    private func sortButton(_ title: String, _ key: TrackSort) -> some View {
        Button {
            sort = sort == key ? nil : key
        } label: {
            HStack(spacing: 4) {
                Text(title)
                if sort == key { Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)) }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(sort == key ? Palette.amberText : Palette.glassDim)
    }
}

struct TrackRow: View {
    let track: Track
    let number: Int
    var showsAlbum = true
    var isCurrent: Bool
    var isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(Palette.amber)
                } else {
                    Text(number.twoDigits)
                }
            }
            .font(.panel(11))
            .foregroundStyle(Palette.glassDim)
            .frame(width: 34, alignment: .leading)

            Text(track.title).frame(maxWidth: .infinity, alignment: .leading)
            Text(track.artist).opacity(0.8).frame(maxWidth: .infinity, alignment: .leading)
            if showsAlbum { Text(track.album).opacity(0.8).frame(maxWidth: .infinity, alignment: .leading) }
            Text(track.duration.clockString).font(.panel(12)).frame(width: 56, alignment: .leading)
            Text(track.format).font(.panel(10)).opacity(0.75).frame(width: 44, alignment: .leading)
        }
        .lineLimit(1)
        .font(.system(size: 14))
        .foregroundStyle(isCurrent ? Palette.amberText : Palette.glassText)
        .shadow(color: Palette.amber.opacity(0.25), radius: 6)
        .padding(.horizontal, 8)
        .frame(height: 34)
        .background(isSelected || isCurrent ? Palette.amber.opacity(isSelected ? 0.16 : 0.08) : .clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.glassRule).frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
