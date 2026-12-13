import SwiftUI

/// A 10½" style metal NAB reel. The body turns; the sheen stays put, the way light sits on a real spinning reel.
struct ReelView: View {
    /// How much tape is wound on: 0 is an empty hub, 1 is a full reel.
    var packFraction: Double
    var angle: Angle

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            ReelArtist.draw(in: context, centre: centre, radius: radius,
                            pack: ReelArtist.packRadius(fraction: packFraction, reelRadius: radius),
                            angle: angle)
        }
        .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 14)
        .accessibilityHidden(true)
    }
}

enum ReelArtist {
    static let hubRatio = 0.29
    static let fullRatio = 0.80

    /// Pack radius for a fraction of tape, keeping tape *area* proportional to playing time.
    static func packRadius(fraction: Double, reelRadius: CGFloat) -> CGFloat {
        let core = reelRadius * hubRatio, full = reelRadius * fullRatio
        let f = min(1, max(0, fraction))
        return sqrt(core * core + f * (full * full - core * core))
    }

    static func draw(in context: GraphicsContext, centre c: CGPoint, radius r: CGFloat, pack: CGFloat, angle: Angle) {
        let ctx = context
        let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))

        // Flange: machined aluminium.
        ctx.fill(disc, with: .radialGradient(
            Gradient(colors: [Color(white: 0.99), Color(white: 0.84), Color(white: 0.62)]),
            center: CGPoint(x: c.x - r * 0.25, y: c.y - r * 0.35), startRadius: 0, endRadius: r * 1.6))
        var ring = r * 0.34
        while ring < r * 0.96 {
            ctx.stroke(circle(c, ring), with: .color(.white.opacity(0.22)), lineWidth: 0.6)
            ctx.stroke(circle(c, ring + 1.5), with: .color(.black.opacity(0.07)), lineWidth: 0.6)
            ring += r * 0.06
        }

        // Windows, rotated with the reel, showing the tape pack and the deck behind.
        let windows = windowPath(centre: c, radius: r, angle: angle)
        var inside = ctx
        inside.clip(to: windows)
        inside.fill(disc, with: .color(Color(white: 0.36)))
        let packPath = circle(c, pack)
        inside.fill(packPath, with: .radialGradient(
            Gradient(stops: [.init(color: Color(red: 0.16, green: 0.11, blue: 0.07), location: 0),
                             .init(color: Color(red: 0.36, green: 0.25, blue: 0.17), location: 0.45),
                             .init(color: Color(red: 0.43, green: 0.30, blue: 0.21), location: 0.9),
                             .init(color: Color(red: 0.23, green: 0.16, blue: 0.11), location: 1)]),
            center: c, startRadius: 0, endRadius: pack))
        var wrap = r * hubRatio
        while wrap < pack {
            inside.stroke(circle(c, wrap), with: .color(.black.opacity(0.16)), lineWidth: 0.7)
            wrap += r * 0.034
        }
        inside.stroke(packPath, with: .color(Color(red: 1, green: 0.84, blue: 0.67).opacity(0.35)), lineWidth: 1.2)

        ctx.stroke(windows, with: .color(.black.opacity(0.55)), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
        ctx.stroke(windows.offsetBy(dx: 1.2, dy: 1.6), with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 1, lineJoin: .round))

        // Rim.
        ctx.stroke(circle(c, r - 0.8), with: .color(.black.opacity(0.45)), lineWidth: 2)
        ctx.stroke(circle(c, r - 3), with: .color(.white.opacity(0.65)), lineWidth: 1)

        // Hub with its three locking prongs.
        let chrome = GraphicsContext.Shading.radialGradient(
            Gradient(colors: [.white, Color(white: 0.79), Color(white: 0.5)]),
            center: CGPoint(x: c.x - r * 0.08, y: c.y - r * 0.1), startRadius: 0, endRadius: r * 0.33)
        ctx.fill(circle(c, r * 0.27), with: chrome)
        ctx.stroke(circle(c, r * 0.27), with: .color(.black.opacity(0.5)), lineWidth: 1.5)
        ctx.fill(circle(c, r * 0.18), with: .color(Color(white: 0.11)))
        for k in 0..<3 {
            let a = angle.radians + Double(k) * 2 * .pi / 3 - .pi / 2
            var prong = Path(roundedRect: CGRect(x: -r * 0.035, y: r * 0.08, width: r * 0.07, height: r * 0.1), cornerRadius: 2)
            prong = prong.applying(CGAffineTransform(rotationAngle: a - .pi / 2).concatenating(CGAffineTransform(translationX: c.x, y: c.y)))
            ctx.fill(prong, with: chrome)
        }
        ctx.fill(circle(c, r * 0.075), with: chrome)

        // Fixed sheen and lower shade.
        ctx.fill(disc, with: .linearGradient(
            Gradient(stops: [.init(color: .white.opacity(0), location: 0.22),
                             .init(color: .white.opacity(0.38), location: 0.38),
                             .init(color: .white.opacity(0.05), location: 0.46),
                             .init(color: .black.opacity(0), location: 0.7),
                             .init(color: .black.opacity(0.28), location: 1)]),
            startPoint: CGPoint(x: c.x - r, y: c.y - r), endPoint: CGPoint(x: c.x + r, y: c.y + r)))
    }

    static func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    /// Three rounded-sector windows, built from points so the arc direction can't flip.
    static func windowPath(centre c: CGPoint, radius r: CGFloat, angle: Angle) -> Path {
        var path = Path()
        let inner = r * 0.31, outer = r * 0.84
        for base in [-90.0, 30.0, 150.0] {
            let mid = base + angle.degrees
            let outerArc = arc(c, outer, from: mid - 30, to: mid + 30)
            let innerArc = arc(c, inner, from: mid + 21, to: mid - 21)
            path.addLines(outerArc + innerArc)
            path.closeSubpath()
        }
        return path
    }

    static func arc(_ c: CGPoint, _ r: CGFloat, from a: Double, to b: Double, steps: Int = 14) -> [CGPoint] {
        (0...steps).map { i in
            let t = (a + (b - a) * Double(i) / Double(steps)) * .pi / 180
            return CGPoint(x: c.x + r * cos(t), y: c.y + r * sin(t))
        }
    }
}
