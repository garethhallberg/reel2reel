import SwiftUI

/// The pointer and the red index line share the same travel, including at the stops.
struct ScrubScale {
    let width: CGFloat
    let inset: CGFloat = 8

    var travel: CGFloat { max(0, width - 2 * inset) }

    func fraction(at x: CGFloat) -> Double {
        guard travel > 0 else { return 0 }
        return min(1, max(0, (x - inset) / travel))
    }

    func x(for fraction: Double) -> CGFloat {
        inset + travel * fraction
    }
}

struct TrackScrubber: View {
    let preview: GestureState<TimeInterval?>
    @Environment(PlayerEngine.self) private var player

    var body: some View {
        let enabled = player.state != .stopped && player.duration > 0
        let time = preview.wrappedValue ?? player.elapsed
        GeometryReader { proxy in
            let scale = ScrubScale(width: proxy.size.width)
            ZStack {
                Canvas { context, size in
                    for i in 0...50 {
                        let height: CGFloat = i.isMultiple(of: 5) ? 6 : 3
                        let x = scale.x(for: Double(i) / 50)
                        let tick = CGRect(x: x - 0.5, y: 8 - height, width: 1, height: height)
                        context.fill(Path(tick.offsetBy(dx: 0, dy: 1)), with: .color(.white.opacity(0.7)))
                        context.fill(Path(tick), with: .color(Palette.engraving))
                    }
                }
                Capsule()
                    .fill(LinearGradient(colors: [.black, Palette.engraving], startPoint: .top, endPoint: .bottom))
                    .frame(width: scale.travel, height: 4)
                    .shadow(color: .white.opacity(0.8), radius: 0, y: 1)
                    .offset(y: 2)
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(colors: [.white, Palette.aluminiumDark, Palette.aluminiumLight, .gray],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 15, height: 20)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Palette.engraving))
                    .overlay(Rectangle().fill(Palette.meterRed).frame(width: 2, height: 18))
                    .shadow(color: .black.opacity(0.45), radius: 1, y: 2)
                    .position(x: scale.x(for: enabled ? min(1, max(0, time / player.duration)) : 0), y: 14)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating(preview) { drag, time, _ in
                    time = scale.fraction(at: drag.location.x) * player.duration
                }
                .onEnded { drag in
                    player.seek(toFraction: scale.fraction(at: drag.location.x))
                })
        }
        .frame(height: 28)
        .id(player.current?.persistentModelID)
        .help("Click to seek or drag to preview a position")
        .accessibilityElement()
        .accessibilityLabel("Track position")
        .accessibilityValue("\(time.clockString) of \(player.duration.clockString)")
        .accessibilityAdjustableAction { direction in
            guard enabled else { return }
            player.seek(toFraction: (time + (direction == .increment ? 5 : -5)) / player.duration)
        }
        .disabled(!enabled)
        .allowsHitTesting(enabled)
        .opacity(enabled ? 1 : 0.45)
    }
}
