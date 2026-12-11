import SwiftUI

/// Instrument-cluster theme: dark, quiet, one accent. Colour only means
/// something (load, redline, read/write); everything else is greyscale.
enum Theme {
    // Surfaces
    static let panel = Color(red: 0.055, green: 0.058, blue: 0.066)
    static let well = Color.white.opacity(0.04)         // insets behind charts
    static let hairline = Color.white.opacity(0.08)

    // Ink
    static let ink = Color.white.opacity(0.92)
    static let inkDim = Color.white.opacity(0.52)
    static let inkFaint = Color.white.opacity(0.28)

    // Signal
    static let accent = Color(red: 1.00, green: 0.45, blue: 0.16)   // needle orange
    static let cool = Color(red: 0.40, green: 0.78, blue: 1.00)     // secondary series
    static let caution = Color(red: 1.00, green: 0.75, blue: 0.20)
    static let redline = Color(red: 1.00, green: 0.23, blue: 0.19)

    /// Where the redline zone starts on every gauge.
    static let redlineStart = 0.85

    static func load(_ f: Double) -> Color { f >= redlineStart ? redline : accent }

    // Type: tracked small caps for labels, monospaced digits for readouts.
    static func label(_ size: CGFloat = 9) -> Font { .system(size: size, weight: .semibold) }
    static func readout(_ size: CGFloat) -> Font { .system(size: size, weight: .medium, design: .rounded).monospacedDigit() }
    static func mono(_ size: CGFloat = 11) -> Font { .system(size: size, weight: .regular).monospacedDigit() }
}

extension View {
    /// Dashboard-style label: uppercase, letter-spaced, dim.
    func gaugeLabel(_ size: CGFloat = 9, color: Color = Theme.inkDim) -> some View {
        self.font(Theme.label(size)).tracking(1.2).textCase(.uppercase).foregroundStyle(color)
    }
}
