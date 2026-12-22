import SwiftUI

extension SleeveDesign.Ink {
    var colours: (Color, Color, Color) {
        switch self {
        case .dusk: (.init(red: 0.07, green: 0.16, blue: 0.23), .init(red: 0.91, green: 0.32, blue: 0.15), .init(red: 0.36, green: 0.55, blue: 0.60))
        case .citrus: (.init(red: 0.17, green: 0.22, blue: 0.11), .init(red: 0.99, green: 0.65, blue: 0.02), .init(red: 0.55, green: 0.63, blue: 0.27))
        case .lagoon: (.init(red: 0.02, green: 0.24, blue: 0.25), .init(red: 1, green: 0.36, blue: 0.26), .init(red: 0.23, green: 0.68, blue: 0.63))
        case .cherry: (.init(red: 0.22, green: 0.07, blue: 0.15), .init(red: 0.92, green: 0.14, blue: 0.14), .init(red: 0.78, green: 0.45, blue: 0.46))
        }
    }
}

/// Fixed print coordinates keep the sleeve and its thumbnail in register.
struct SleeveCover: View {
    let design: SleeveDesign
    let label: String
    let number: String
    static let paper = Color(red: 0.96, green: 0.91, blue: 0.78)

    var body: some View {
        let (ink, accent, _) = design.palette.colours
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                HStack(spacing: -4) {
                    ForEach(0..<2) { _ in Circle().strokeBorder(accent, lineWidth: 5).frame(width: 17, height: 17) }
                }
                Text("REEL2REEL RECORDS").tracking(1.2)
                Spacer()
                Text(number)
            }
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .frame(height: 26)
            Rectangle().frame(height: 2)
            Text(design.title.uppercased().replacingOccurrences(of: " ", with: "  ")).font(.system(size: 52, weight: .black))
                .tracking(-0.35).lineLimit(1).minimumScaleFactor(0.25).frame(height: 62)
            illustration.frame(height: 320).clipped()
            HStack {
                Text(label.uppercased()).tracking(1).lineLimit(1)
                Spacer()
                Text("STEREO").tracking(3)
            }
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .padding(.top, 12)
        }
        .foregroundStyle(ink)
        .frame(width: 432)
        .frame(width: 480, height: 480)
        .background(Self.paper)
    }

    private var illustration: some View {
        Canvas { context, _ in
            let (ink, accent, mid) = design.palette.colours
            let n = design.repeats
            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colour: Color) {
                context.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(colour))
            }
            func disc(_ x: Double, _ y: Double, _ r: Double, _ colour: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r)), with: .color(colour))
            }
            rect(0, 0, 432, 320, ink)
            switch design.motif {
            case .rain:
                disc(292, 125, 103, accent)
                for i in 0..<(n * 9) {
                    let x = Double(i) * 540 / Double(n * 9)
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: 0))
                    line.addLine(to: CGPoint(x: x - 110, y: 320))
                    context.stroke(line, with: .color(Self.paper.opacity(i % 4 == 0 ? 0.75 : 0.32)), lineWidth: 1)
                }
                for i in 0..<15 {
                    let x = Double(i * 30)
                    let y = Double(100 + (i * 71 + n * 17) % 106)
                    rect(x, y, 31, 240-y, mid)
                    rect(x+8, y-12, 6, 14, mid)
                }
                for i in 0..<10 {
                    let x = Double(i * 45)
                    let y = Double(145 + (i * 67 + n * 13) % 82)
                    rect(x, y, 46, 250-y, ink)
                    for j in 0..<12 where (j * 7 + i * 3) % 5 < 2 {
                        rect(x+7+Double(j%4)*9, y+7+Double(j/4)*11, 4, 6, i%3 == 0 ? accent : Self.paper)
                    }
                }
                for i in 0..<18 {
                    let y = Double(249 + i*4)
                    rect(0, y, 432, 2, mid.opacity(0.65))
                    rect(236 + Double((i*19)%67), y, Double(91 - i*4), 2, accent)
                }
            case .orbit:
                for (x, y, colour) in [(120.0, 118.0, mid), (304.0, 210.0, accent)] {
                    for i in 0..<n {
                        disc(x, y, 180 * (1 - Double(i)/Double(n)), i.isMultiple(of: 2) ? colour : ink)
                    }
                    disc(x, y, 11, Self.paper)
                }
            case .pulse:
                let width = 432 / Double(n * 3)
                for i in 0..<(n * 3) {
                    let centre = 160 + 67 * sin(Double(i) * 0.34)
                    let height = 38 + 44 * (1 + cos(Double(i) * 0.57))
                    rect(Double(i)*width, centre-height, width*0.8, height*2, [accent, mid, Self.paper][i%3])
                }
            }
        }
    }
}
