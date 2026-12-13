import SwiftUI

/// Backlit VU meter behind glass. The needle has spring ballistics, like a real movement.
struct VUMeter: View {
    var level: Double
    var label: String
    var width: CGFloat = 150
    var height: CGFloat = 98

    var body: some View {
        let pivot = CGPoint(x: width / 2, y: height * 0.86)
        let length = height * 0.66

        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                drawFace(context, pivot: pivot, radius: height * 0.62)
            }
            Rectangle()
                .fill(Color(white: 0.07))
                .frame(width: 1.6, height: length)
                .shadow(color: .black.opacity(0.25), radius: 0, x: 2, y: 3)
                .rotationEffect(.degrees(-46 + 92 * min(1, max(0, level))), anchor: .bottom)
                .position(x: pivot.x, y: pivot.y - length / 2)
                .animation(.interpolatingSpring(stiffness: 170, damping: 14), value: level)
            RoundedRectangle(cornerRadius: 3)
                .fill(Color(white: 0.11))
                .frame(width: 52, height: height - pivot.y + 4)
                .position(x: pivot.x, y: pivot.y + (height - pivot.y + 4) / 2 - 4)
            LinearGradient(stops: [.init(color: .white.opacity(0.5), location: 0),
                                   .init(color: .white.opacity(0.08), location: 0.42),
                                   .init(color: .clear, location: 0.43)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(0.55), lineWidth: 4).blur(radius: 3))
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color(white: 0.17)))
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [Color(white: 0.85), Color(white: 0.55)], startPoint: .top, endPoint: .bottom)))
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
        .accessibilityElement()
        .accessibilityLabel("\(label) level")
        .accessibilityValue("\(Int(level * 100)) percent")
    }

    private func drawFace(_ context: GraphicsContext, pivot: CGPoint, radius: CGFloat) {
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        context.fill(Path(rect), with: .radialGradient(
            Gradient(colors: [Color(red: 1, green: 0.96, blue: 0.84), Palette.meterFace]),
            center: CGPoint(x: width / 2, y: height * 0.8), startRadius: 0, endRadius: width * 0.8))

        func point(_ deg: Double, _ r: CGFloat) -> CGPoint {
            let t = deg * .pi / 180
            return CGPoint(x: pivot.x + r * cos(t), y: pivot.y + r * sin(t))
        }
        let start = -136.0, redStart = -61.0, end = -44.0
        var scale = Path()
        scale.addLines(ReelArtist.arc(pivot, radius, from: start, to: redStart, steps: 30))
        context.stroke(scale, with: .color(Palette.meterInk), lineWidth: 1.4)
        var red = Path()
        red.addLines(ReelArtist.arc(pivot, radius, from: redStart, to: end, steps: 12))
        context.stroke(red, with: .color(Palette.meterRed), lineWidth: 3.5)

        for i in 0...10 {
            let deg = start + Double(i) * (end - start) / 10
            let long = i % 2 == 0
            var tick = Path()
            tick.move(to: point(deg, radius))
            tick.addLine(to: point(deg, radius - (long ? 9 : 5)))
            context.stroke(tick, with: .color(i >= 8 ? Palette.meterRed : Palette.meterInk), lineWidth: long ? 1.6 : 1)
        }
        for (i, text) in [(0, "20"), (4, "7"), (6, "3"), (8, "0"), (10, "+3")] {
            let deg = start + Double(i) * (end - start) / 10
            context.draw(Text(text).font(.system(size: 9, design: .monospaced)).foregroundStyle(i >= 8 ? Palette.meterRed : Palette.meterInk),
                         at: point(deg, radius + 10))
        }
        context.draw(Text("VU").font(.system(size: 13, design: .serif).italic()).foregroundStyle(Palette.meterInk),
                     at: CGPoint(x: width / 2, y: height * 0.6))
        context.draw(Text(label).font(.system(size: 8, design: .monospaced)).foregroundStyle(Palette.meterInk),
                     at: CGPoint(x: width - 10, y: height - 9), anchor: .trailing)
    }
}
