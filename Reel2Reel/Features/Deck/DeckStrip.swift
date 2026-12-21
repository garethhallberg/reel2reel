import SwiftUI

/// The deck folded away: two small reels, the label strip and the essential keys.
struct DeckStrip: View {
    var onPullOut: () -> Void
    @Environment(PlayerEngine.self) private var player
    @GestureState private var preview: TimeInterval?

    var body: some View {
        HStack(spacing: 18) {
            TimelineView(.animation(paused: !player.isPlaying)) { timeline in
                let position = preview ?? player.position(at: timeline.date)
                let fraction = player.duration > 0 ? position / player.duration : 0
                HStack(spacing: 10) {
                    ReelView(packFraction: player.current == nil ? 1 : 1 - fraction,
                             angle: .degrees(DeckGeometry.reelAngle(position: position, packRadius: 40)))
                        .frame(width: 92, height: 92)
                    ReelView(packFraction: player.current == nil ? 0 : fraction,
                             angle: .degrees(DeckGeometry.reelAngle(position: position, packRadius: 30)))
                        .frame(width: 92, height: 92)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                LabelTape(title: player.current?.title ?? "No reel loaded",
                          subtitle: player.current?.artist ?? "Double-click a track below")
                HStack(spacing: 8) {
                    TrackScrubber(preview: $preview)
                    Text("\((preview ?? player.elapsed).clockString) / \(player.duration.clockString)")
                        .font(.panel(11, weight: .semibold))
                        .foregroundStyle(Palette.engraving)
                        .fixedSize()
                }
            }
            .frame(maxWidth: 420, alignment: .leading)

            Spacer()

            HStack(spacing: 6) {
                Button { player.previous() } label: { Image(systemName: "backward.fill") }
                    .accessibilityLabel("Previous")
                Button { player.togglePlayPause() } label: { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill") }
                    .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Button { player.next() } label: { Image(systemName: "forward.fill") }
                    .accessibilityLabel("Next")
            }
            .buttonStyle(PanelKeyStyle(finish: .silver, height: 40))
            .frame(width: 180)

            Button(action: onPullOut) {
                Label("PULL OUT THE DECK", systemImage: "chevron.down")
            }
            .buttonStyle(PanelKeyStyle(finish: .silver, height: 40))
            .frame(width: 210)
        }
        .padding(.horizontal, 36)
        .frame(height: 120)
        .background(BrushedAluminium())
        .overlay(alignment: .topLeading) { Screw(rotation: 20).padding(10) }
        .overlay(alignment: .bottomTrailing) { Screw(rotation: 70).padding(10) }
        .shadow(color: .black.opacity(0.5), radius: 8, y: 6)
        .zIndex(1)
    }
}
