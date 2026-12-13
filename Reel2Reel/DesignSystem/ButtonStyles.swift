import SwiftUI

/// Chunky piano-key transport button. `latched` holds it down, as Play does on a real deck.
struct PianoKeyStyle: ButtonStyle {
    var latched = false
    var glow: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || latched
        configuration.label
            .foregroundStyle(Color(white: 0.17))
            .frame(width: 62, height: 58)
            .background {
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(colors: down
                                         ? [Color(white: 0.84), Color(white: 0.77)]
                                         : [Color(white: 0.97), Color(white: 0.88), Color(white: 0.77)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .top) {
                        Rectangle().fill(.white.opacity(down ? 0.25 : 0.95)).frame(height: 1).padding(.horizontal, 3)
                    }
            }
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: [Color(white: 0.54), Color(white: 0.3)], startPoint: .top, endPoint: .bottom))
                    .offset(y: down ? 2 : 8)
            }
            .shadow(color: (latched ? glow : nil)?.opacity(0.45) ?? .black.opacity(0.45),
                    radius: down ? 5 : 8, y: down ? 3 : 11)
            .offset(y: down ? 6 : 0)
            .animation(.easeOut(duration: 0.07), value: down)
    }
}

/// Rack push-button with an indicator lamp.
struct RackButtonStyle: ButtonStyle {
    var lit: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed || lit
        HStack(spacing: 8) {
            Circle()
                .fill(lit ? Palette.amber : Color(red: 0.29, green: 0.23, blue: 0.13))
                .frame(width: 7, height: 7)
                .shadow(color: lit ? Palette.amber.opacity(0.9) : .clear, radius: 5)
            configuration.label
                .font(.panel(11))
                .tracking(2)
                .foregroundStyle(Color(red: 0.85, green: 0.84, blue: 0.81))
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .background {
            RoundedRectangle(cornerRadius: 4)
                .fill(LinearGradient(colors: down ? [Color(white: 0.16), Color(white: 0.2)] : [Color(white: 0.3), Color(white: 0.21)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) { Rectangle().fill(.white.opacity(down ? 0.04 : 0.18)).frame(height: 1) }
        }
        .background {
            RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.07)).offset(y: down ? 1 : 4)
        }
        .shadow(color: .black.opacity(0.5), radius: down ? 2 : 6, y: down ? 1 : 6)
        .offset(y: down ? 3 : 0)
        .animation(.easeOut(duration: 0.07), value: down)
    }
}

/// Amber or silver rectangular key for actions like "Spool a new reel".
struct PanelKeyStyle: ButtonStyle {
    enum Finish { case amber, silver, dark }
    var finish: Finish = .amber
    var height: CGFloat = 40

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        let (top, bottom, side, text): (Color, Color, Color, Color) = switch finish {
        case .amber: (Color(red: 0.94, green: 0.75, blue: 0.43), Palette.amberDeep, Color(red: 0.48, green: 0.33, blue: 0.09), Color(red: 0.16, green: 0.11, blue: 0.03))
        case .silver: (Color(white: 0.97), Color(white: 0.77), Color(white: 0.43), Color(white: 0.17))
        case .dark: (Color(white: 0.3), Color(white: 0.21), Color(white: 0.07), Color(red: 0.85, green: 0.84, blue: 0.81))
        }
        configuration.label
            .font(.panel(11, weight: .semibold))
            .tracking(2)
            .foregroundStyle(text)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(RoundedRectangle(cornerRadius: 4).fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)))
            .background(RoundedRectangle(cornerRadius: 4).fill(side).offset(y: down ? 1 : 4))
            .shadow(color: .black.opacity(0.5), radius: down ? 2 : 6, y: down ? 1 : 6)
            .offset(y: down ? 3 : 0)
            .animation(.easeOut(duration: 0.07), value: down)
    }
}
