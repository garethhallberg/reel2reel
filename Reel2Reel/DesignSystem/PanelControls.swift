import SwiftUI

/// Mechanical drum counter: each digit sits on a shaded cylinder and rolls when it changes.
struct TapeCounter: View {
    var time: TimeInterval
    var digitSize: CGFloat = 30

    var body: some View {
        let digits = time.counterDigits
        HStack(spacing: 3) {
            ForEach(Array(digits.enumerated()), id: \.offset) { _, digit in
                Text(String(digit))
                    .font(.system(size: digitSize, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color(red: 0.96, green: 0.95, blue: 0.92))
                    .contentTransition(.numericText(countsDown: false))
                    .frame(width: digitSize, height: digitSize * 1.5)
                    .background(LinearGradient(stops: [.init(color: .black, location: 0),
                                                       .init(color: Color(white: 0.18), location: 0.22),
                                                       .init(color: Color(white: 0.23), location: 0.5),
                                                       .init(color: Color(white: 0.18), location: 0.78),
                                                       .init(color: .black, location: 1)],
                                               startPoint: .top, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: 2))
            }
        }
        .animation(.snappy(duration: 0.25), value: digits)
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.07)))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color(white: 0.55), lineWidth: 2))
        .shadow(color: .white.opacity(0.7), radius: 0, y: 1)
        .accessibilityElement()
        .accessibilityLabel("Elapsed time")
        .accessibilityValue(time.clockString)
    }
}

/// Embossed label-maker tape for the track title.
struct LabelTape: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title.uppercased())
                .font(.panel(17, weight: .semibold))
                .tracking(3)
            Text(subtitle.uppercased())
                .font(.panel(12))
                .tracking(2)
                .foregroundStyle(Color(red: 0.85, green: 0.83, blue: 0.78))
        }
        .lineLimit(1)
        .foregroundStyle(Color(red: 0.96, green: 0.95, blue: 0.92))
        .shadow(color: .black.opacity(0.9), radius: 0, y: -1)
        .shadow(color: .white.opacity(0.35), radius: 0, y: 1)
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .background(LinearGradient(colors: [Color(white: 0.1), Color(white: 0.04)], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .shadow(color: .black.opacity(0.45), radius: 3, y: 3)
        .rotationEffect(.degrees(-0.4))
    }
}

/// Knurled panel knob. Drag up or down, or use the arrow keys with VoiceOver.
struct PanelKnob: View {
    var label: String
    var steps: Int? = nil
    @Binding var value: Double
    var size: CGFloat = 64
    @State private var dragStart: Double?

    private var reading: String {
        guard let steps else { return "\(Int(value * 100)) percent" }
        return value == 0 ? "OFF" : "\(Int((value * Double(steps)).rounded())) s"
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Canvas { context, canvasSize in
                    let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let r = min(canvasSize.width, canvasSize.height) / 2
                    for i in 0..<120 {
                        var wedge = Path()
                        wedge.move(to: c)
                        wedge.addLines(ReelArtist.arc(c, r, from: Double(i) * 3, to: Double(i) * 3 + 3, steps: 1))
                        wedge.closeSubpath()
                        context.fill(wedge, with: .color(i % 2 == 0 ? Color(white: 0.23) : Color(white: 0.56)))
                    }
                }
                Circle()
                    .fill(RadialGradient(colors: [.white, Color(white: 0.83), Color(white: 0.54), Color(white: 0.36)],
                                         center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: size * 0.55))
                    .padding(9)
                    .overlay(alignment: .top) {
                        Capsule().fill(Color(red: 0.75, green: 0.22, blue: 0.17))
                            .frame(width: 3, height: size * 0.22)
                            .padding(.top, 13)
                    }
                    .rotationEffect(.degrees(-135 + 270 * value))
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.45), radius: 6, y: 7)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let start = dragStart ?? value
                    dragStart = start
                    value = min(1, max(0, start - Double(drag.translation.height) / 160))
                }
                .onEnded { _ in dragStart = nil })
            EngravedLabel(steps == nil ? label : "\(label) · \(reading)")
        }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(reading)
        .accessibilityAdjustableAction { direction in
            let step = 1 / Double(steps ?? 20)
            switch direction {
            case .increment: value = min(1, value + step)
            case .decrement: value = max(0, value - step)
            @unknown default: break
            }
        }
    }
}
