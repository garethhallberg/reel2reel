import SwiftUI

/// Head block, tension arms, guide rollers, capstan, pinch roller and the tape threaded through them.
struct TapeTransportView: View {
    let geometry: DeckGeometry
    var supplyPack: CGFloat
    var takeUpPack: CGFloat

    var body: some View {
        Canvas { context, _ in
            let g = geometry
            let chrome = { (centre: CGPoint, r: CGFloat) -> GraphicsContext.Shading in
                .radialGradient(Gradient(colors: [.white, Color(white: 0.81), Color(white: 0.44)]),
                                center: CGPoint(x: centre.x - r * 0.3, y: centre.y - r * 0.4), startRadius: 0, endRadius: r * 1.6)
            }

            // Head cover.
            let cover = Path(roundedRect: CGRect(x: g.headOrigins[0] - 60, y: g.tapeY + 6, width: 300, height: 104), cornerRadius: 10)
            context.fill(cover.offsetBy(dx: 3, dy: 8), with: .color(.black.opacity(0.35)))
            context.fill(cover, with: .linearGradient(Gradient(colors: [Color(white: 0.23), Color(white: 0.16), Color(white: 0.09)]),
                                                     startPoint: CGPoint(x: 0, y: g.tapeY), endPoint: CGPoint(x: 0, y: g.tapeY + 110)))
            context.draw(Text("3 HEAD · 7½ / 15 IPS").font(.panel(9)).tracking(3).foregroundStyle(Color(white: 0.56)),
                         at: CGPoint(x: g.headOrigins[1] + g.headWidth / 2, y: g.tapeY + 92))

            // Erase, record and play heads.
            for (x, name) in zip(g.headOrigins, ["ERASE", "REC", "PLAY"]) {
                let head = Path(roundedRect: CGRect(x: x, y: g.tapeY, width: g.headWidth, height: 40), cornerRadius: 5)
                context.fill(head, with: .linearGradient(Gradient(colors: [Color(white: 0.55), Color(white: 0.96), Color(white: 0.7), Color(white: 0.42)]),
                                                        startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + g.headWidth, y: 0)))
                context.stroke(head, with: .color(.black.opacity(0.55)), lineWidth: 1)
                context.fill(Path(CGRect(x: x + g.headWidth / 2 - 1.5, y: g.tapeY, width: 3, height: 40)), with: .color(.black.opacity(0.45)))
                context.draw(Text(name).font(.panel(8)).foregroundStyle(Color(white: 0.79)),
                             at: CGPoint(x: x + g.headWidth / 2, y: g.tapeY + 56))
            }

            // Tension arms.
            for (pivot, guide) in [(g.leftPivot, g.leftGuide), (g.rightPivot, g.rightGuide)] {
                var arm = Path()
                arm.move(to: pivot)
                arm.addLine(to: guide)
                context.stroke(arm.offsetBy(dx: 3, dy: 6), with: .color(.black.opacity(0.3)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                context.stroke(arm, with: .linearGradient(Gradient(colors: [Color(white: 0.5), Color(white: 0.96), Color(white: 0.5)]),
                                                          startPoint: CGPoint(x: pivot.x - 4, y: pivot.y), endPoint: CGPoint(x: pivot.x + 4, y: pivot.y)),
                               style: StrokeStyle(lineWidth: 7, lineCap: .round))
                context.fill(ReelArtist.circle(pivot, 9), with: chrome(pivot, 9))
            }

            // The tape itself.
            let tape = tapePath()
            context.stroke(tape, with: .color(Palette.tape), lineWidth: 3)
            context.stroke(tape.offsetBy(dx: 0, dy: -1), with: .color(Color(red: 0.75, green: 0.55, blue: 0.39).opacity(0.55)), lineWidth: 1)

            // Rollers, capstan and pinch roller sit over the tape.
            for guide in [g.leftGuide, g.rightGuide] {
                context.fill(ReelArtist.circle(CGPoint(x: guide.x + 2, y: guide.y + 4), g.guideRadius + 3), with: .color(.black.opacity(0.35)))
                context.fill(ReelArtist.circle(guide, g.guideRadius), with: chrome(guide, g.guideRadius))
                context.stroke(ReelArtist.circle(guide, g.guideRadius - 6), with: .color(.black.opacity(0.35)), lineWidth: 1)
                context.fill(ReelArtist.circle(guide, 2.5), with: .color(Color(white: 0.27)))
            }
            context.fill(ReelArtist.circle(g.capstan, 8), with: chrome(g.capstan, 8))
            context.fill(ReelArtist.circle(CGPoint(x: g.pinchRoller.x + 3, y: g.pinchRoller.y + 6), 21), with: .color(.black.opacity(0.35)))
            context.fill(ReelArtist.circle(g.pinchRoller, 19), with: .color(Color(white: 0.08)))
            context.stroke(ReelArtist.circle(g.pinchRoller, 13), with: .color(.white.opacity(0.12)), lineWidth: 3)
            context.fill(ReelArtist.circle(g.pinchRoller, 5), with: chrome(g.pinchRoller, 5))
        }
        .accessibilityHidden(true)
    }

    private func tapePath() -> Path {
        let g = geometry
        var path = Path()
        let bottomLeft = CGPoint(x: g.leftGuide.x, y: g.tapeY)
        let bottomRight = CGPoint(x: g.rightGuide.x, y: g.tapeY)

        if let supply = g.supplyTangent(packRadius: supplyPack) {
            path.move(to: supply.0)
            path.addLine(to: supply.1)
            path.addLines(around(g.leftGuide, from: supply.1, to: bottomLeft))
        } else {
            path.move(to: bottomLeft)
        }
        path.addLine(to: bottomRight)
        if let takeUp = g.takeUpTangent(packRadius: takeUpPack) {
            path.addLines(around(g.rightGuide, from: bottomRight, to: takeUp.0))
            path.addLine(to: takeUp.1)
        }
        return path
    }

    /// Points along the shorter arc of a roller between two points on its rim.
    private func around(_ centre: CGPoint, from a: CGPoint, to b: CGPoint) -> [CGPoint] {
        var start = atan2(a.y - centre.y, a.x - centre.x) * 180 / .pi
        let end = atan2(b.y - centre.y, b.x - centre.x) * 180 / .pi
        if start - end > 180 { start -= 360 }
        if end - start > 180 { start += 360 }
        return ReelArtist.arc(centre, geometry.guideRadius, from: start, to: end, steps: 8)
    }
}
