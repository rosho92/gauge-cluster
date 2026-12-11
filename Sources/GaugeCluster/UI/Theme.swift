import SwiftUI

/// Matches Sweeply's look: deep ocean gradient, glassy cards with hairline
/// borders, mint→sky accents, amber/coral for hot values.
enum Theme {
    // Surfaces
    static let bgTop = Color(red: 0.04, green: 0.13, blue: 0.20)
    static let bgBottom = Color(red: 0.03, green: 0.24, blue: 0.26)
    static let card = Color.white.opacity(0.065)
    static let stroke = Color.white.opacity(0.09)
    static let well = Color.white.opacity(0.04)          // insets behind charts
    static let hairline = Color.white.opacity(0.08)

    static var background: LinearGradient {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // Ink
    static let ink = Color.white.opacity(0.92)
    static let inkDim = Color.white.opacity(0.58)
    static let inkFaint = Color.white.opacity(0.30)

    // Signal
    static let accent = Color(red: 0.24, green: 0.88, blue: 0.70)    // mint
    static let cool = Color(red: 0.36, green: 0.70, blue: 0.98)      // sky
    static let caution = Color(red: 0.99, green: 0.74, blue: 0.33)   // amber
    static let redline = Color(red: 0.98, green: 0.45, blue: 0.42)   // coral

    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, cool], startPoint: .leading, endPoint: .trailing)
    }

    /// Where the redline zone starts on every gauge.
    static let redlineStart = 0.85

    static func load(_ f: Double) -> Color {
        f >= redlineStart ? redline : f >= 0.7 ? caution : accent
    }

    // Type
    static func label(_ size: CGFloat = 11) -> Font { .system(size: size, weight: .medium) }
    static func heading(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .bold) }
    static func readout(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .rounded).monospacedDigit() }
    static func mono(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .regular).monospacedDigit() }
}

extension View {
    /// Secondary label, Sweeply-style: dim, medium weight.
    func gaugeLabel(_ size: CGFloat = 11, color: Color = Theme.inkDim) -> some View {
        self.font(Theme.label(size)).foregroundStyle(color)
    }

    /// Sweeply card: translucent fill, hairline border, continuous corners.
    func card(padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }
}

/// Mint outlined pill, like Sweeply's secondary buttons.
struct OutlineButtonStyle: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(active ? Color.black.opacity(0.8) : Theme.accent)
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(active ? AnyShapeStyle(Theme.accentGradient)
                                 : AnyShapeStyle(Theme.accent.opacity(configuration.isPressed ? 0.25 : 0.10)))
            )
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.accent.opacity(active ? 0 : 0.55), lineWidth: 1))
            .contentShape(Rectangle())
    }
}
