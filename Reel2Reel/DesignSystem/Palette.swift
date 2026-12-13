import SwiftUI

/// Studio Deck colours: brushed aluminium, dark anodised rack metal, amber lamps and warm display glass.
enum Palette {
    static let chassis = Color(red: 0.086, green: 0.090, blue: 0.102)

    static let aluminiumLight = Color(red: 0.89, green: 0.90, blue: 0.91)
    static let aluminiumDark = Color(red: 0.75, green: 0.76, blue: 0.78)
    static let engraving = Color(red: 0.29, green: 0.30, blue: 0.32)

    static let anodised = Color(red: 0.15, green: 0.157, blue: 0.172)
    static let rackLabel = Color(red: 0.60, green: 0.59, blue: 0.56)

    static let amber = Color(red: 1.0, green: 0.71, blue: 0.28)
    static let amberDeep = Color(red: 0.79, green: 0.54, blue: 0.17)
    static let amberText = Color(red: 1.0, green: 0.81, blue: 0.48)

    static let glassText = Color(red: 0.94, green: 0.89, blue: 0.80)
    static let glassDim = Color(red: 0.66, green: 0.58, blue: 0.48)
    static let glassRule = Color(red: 0.13, green: 0.12, blue: 0.09)

    static let meterFace = Color(red: 0.95, green: 0.89, blue: 0.72)
    static let meterInk = Color(red: 0.16, green: 0.13, blue: 0.09)
    static let meterRed = Color(red: 0.64, green: 0.13, blue: 0.09)

    static let tape = Color(red: 0.23, green: 0.15, blue: 0.10)
    static let paper = Color(red: 0.96, green: 0.92, blue: 0.85)
}

extension Font {
    /// Engraved panel lettering.
    static func panel(_ size: CGFloat, weight: Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}
