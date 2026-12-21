import SwiftUI

/// The Studio Deck: a brushed aluminium tape machine that plays your library.
struct DeckView: View {
    var onFold: () -> Void

    @Environment(PlayerEngine.self) private var player
    @GestureState private var preview: TimeInterval?
    static let height: CGFloat = 440

    var body: some View {
        @Bindable var player = player

        GeometryReader { proxy in
            let g = DeckGeometry(size: proxy.size)
            ZStack(alignment: .topLeading) {
                BrushedAluminium()
                screws(in: proxy.size)

                EngravedLabel("REEL2REEL · STUDIO DECK", size: 11)
                    .position(x: proxy.size.width / 2, y: 16)

                TimelineView(.animation(paused: !player.isPlaying)) { timeline in
                    let position = preview ?? player.position(at: timeline.date)
                    let fraction = player.duration > 0 ? position / player.duration : 0
                    let supply = ReelArtist.packRadius(fraction: player.current == nil ? 1 : 1 - fraction, reelRadius: g.reelRadius)
                    let takeUp = ReelArtist.packRadius(fraction: player.current == nil ? 0 : fraction, reelRadius: g.reelRadius)
                    ZStack(alignment: .topLeading) {
                        TapeTransportView(geometry: g, supplyPack: supply, takeUpPack: takeUp)
                        ReelView(packFraction: player.current == nil ? 1 : 1 - fraction,
                                 angle: .degrees(DeckGeometry.reelAngle(position: position, packRadius: supply)))
                            .frame(width: g.reelDiameter, height: g.reelDiameter)
                            .position(g.leftReel)
                        ReelView(packFraction: player.current == nil ? 0 : fraction,
                                 angle: .degrees(DeckGeometry.reelAngle(position: position, packRadius: takeUp)))
                            .frame(width: g.reelDiameter, height: g.reelDiameter)
                            .position(g.rightReel)
                    }
                }

                meterBridge
                    .position(x: proxy.size.width / 2, y: 150)

                TrackScrubber(preview: $preview)
                    .frame(width: 440)
                    .position(x: proxy.size.width / 2, y: 262)

                PanelKnob(label: "VOLUME", value: $player.volume)
                    .position(x: 96, y: proxy.size.height - 58)

                PanelKnob(label: "CROSSFADE", steps: 15, value: Binding(
                    get: { Double(player.crossfade) / 15 },
                    set: { player.crossfade = Int(($0 * 15).rounded()) }
                ))
                .position(x: 214, y: proxy.size.height - 58)
                .help("Drag up or down to mix tracks for up to 15 seconds")

                transportKeys
                    .position(x: proxy.size.width - 178, y: proxy.size.height - 62)

                Button(action: onFold) {
                    Label("FOLD DECK", systemImage: "chevron.up")
                        .font(.panel(10, weight: .semibold))
                }
                .buttonStyle(PanelKeyStyle(finish: .silver, height: 26))
                .frame(width: 132)
                .position(x: proxy.size.width - 120, y: 20)
                .help("Fold the deck away to see more of the library")
            }
        }
        .frame(height: Self.height)
        .shadow(color: .black.opacity(0.5), radius: 8, y: 6)
        .zIndex(1)
    }

    private var meterBridge: some View {
        VStack(spacing: 26) {
            HStack(spacing: 20) {
                VUMeter(level: player.levelLeft, label: "LEFT")
                VStack(spacing: 6) {
                    TapeCounter(time: preview ?? player.elapsed)
                    EngravedLabel("MIN · SEC · \(player.duration.clockString)", size: 9)
                }
                VUMeter(level: player.levelRight, label: "RIGHT")
            }
            LabelTape(title: player.current?.title ?? "No reel loaded",
                      subtitle: player.current.map { "\($0.artist) · \($0.album)" } ?? "Double-click a track below")
                .frame(maxWidth: 520)
        }
    }

    private var transportKeys: some View {
        HStack(spacing: 6) {
            Button { player.previous() } label: { Image(systemName: "backward.fill") }
                .buttonStyle(PianoKeyStyle())
                .help("Back to the start, or the previous track")
                .accessibilityLabel("Previous")
            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .foregroundStyle(Color(red: 0.11, green: 0.48, blue: 0.23))
            }
            .buttonStyle(PianoKeyStyle(latched: player.isPlaying, glow: .green))
            .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
            Button { player.stop() } label: { Image(systemName: "stop.fill") }
                .buttonStyle(PianoKeyStyle())
                .accessibilityLabel("Stop")
            Button { player.next() } label: { Image(systemName: "forward.fill") }
                .buttonStyle(PianoKeyStyle())
                .help("Next track")
                .accessibilityLabel("Next")
        }
        .font(.system(size: 18, weight: .bold))
    }

    private func screws(in size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            Screw(rotation: 20).position(x: 20, y: 20)
            Screw(rotation: 70).position(x: size.width - 20, y: size.height - 20)
            Screw(rotation: 110).position(x: 20, y: size.height - 20)
            Screw(rotation: 45).position(x: size.width - 250, y: 20)
        }
    }
}
