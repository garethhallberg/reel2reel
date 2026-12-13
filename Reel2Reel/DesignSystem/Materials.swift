import SwiftUI

/// Brushed aluminium deck plate: fine vertical grain, a soft overhead highlight and bevelled edges.
struct BrushedAluminium: View {
    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(rect), with: .linearGradient(
                Gradient(colors: [Palette.aluminiumLight, Palette.aluminiumDark]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            var rng = SeededRandom(seed: 7)
            var x: CGFloat = 0
            while x < size.width {
                let light = rng.next() > 0.5
                let alpha = 0.03 + rng.next() * 0.07
                context.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)),
                             with: .color(light ? .white.opacity(alpha) : .black.opacity(alpha * 0.6)))
                x += 1 + CGFloat(Int(rng.next() * 3))
            }

            context.fill(Path(rect), with: .radialGradient(
                Gradient(colors: [.white.opacity(0.5), .white.opacity(0)]),
                center: CGPoint(x: size.width * 0.3, y: 0), startRadius: 0, endRadius: size.width * 0.7))
        }
        .overlay(alignment: .top) { Rectangle().fill(.white).frame(height: 2) }
        .overlay(alignment: .bottom) { Rectangle().fill(Color(white: 0.55)).frame(height: 3) }
    }
}

/// Dark anodised rack panel with a fine horizontal grain.
struct AnodisedPanel: View {
    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.anodised))
            var y: CGFloat = 0
            var rng = SeededRandom(seed: 11)
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                             with: .color(rng.next() > 0.5 ? .white.opacity(0.035) : .black.opacity(0.06)))
                y += 2 + CGFloat(Int(rng.next() * 2))
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.12)).frame(height: 1) }
    }
}

/// Recessed smoked-glass display window. Wraps the library lists.
struct GlassDisplay<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                RadialGradient(colors: [Color(red: 0.11, green: 0.10, blue: 0.08), Color(red: 0.04, green: 0.04, blue: 0.03)],
                               center: .top, startRadius: 0, endRadius: 700)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(.black.opacity(0.9), lineWidth: 6)
                    .blur(radius: 6)
                    .allowsHitTesting(false)
            }
            .overlay {
                LinearGradient(stops: [.init(color: .white.opacity(0.08), location: 0),
                                       .init(color: .white.opacity(0.02), location: 0.3),
                                       .init(color: .clear, location: 0.31)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .padding(6)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [Color(white: 0.05), Color(white: 0.19)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.1), lineWidth: 1))
            }
    }
}

/// Slotted panel screw.
struct Screw: View {
    var rotation: Double = 30
    var size: CGFloat = 12

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [.white, Color(white: 0.73), Color(white: 0.42)],
                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.7))
            .overlay(Capsule().fill(Color(white: 0.3)).frame(width: size - 2, height: 2).rotationEffect(.degrees(rotation)))
            .overlay(Circle().stroke(.black.opacity(0.35), lineWidth: 1))
            .frame(width: size, height: size)
            .shadow(color: .white.opacity(0.5), radius: 0, y: 1)
            .accessibilityHidden(true)
    }
}

/// Engraved panel lettering with a light lower edge.
struct EngravedLabel: View {
    let text: String
    var size: CGFloat = 10
    var dark = false

    init(_ text: String, size: CGFloat = 10, dark: Bool = false) {
        self.text = text
        self.size = size
        self.dark = dark
    }

    var body: some View {
        Text(text)
            .font(.panel(size))
            .tracking(size * 0.3)
            .foregroundStyle(dark ? Palette.rackLabel : Palette.engraving)
            .shadow(color: dark ? .black.opacity(0.7) : .white.opacity(0.8), radius: 0, y: dark ? -1 : 1)
    }
}

/// Small deterministic generator so textures look the same on every launch.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state % 10_000) / 10_000
    }
}
