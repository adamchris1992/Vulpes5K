import SwiftUI

enum SZTheme {
    // MARK: - Colors
    static let background = Color(hex: 0x0A0B0E)
    static let surface = Color(hex: 0x14161D)
    static let surfaceElevated = Color(hex: 0x1B1E28)
    static let border = Color(hex: 0x232733)

    static let textPrimary = Color(hex: 0xF4F6FA)
    static let textSecondary = Color(hex: 0x8E95A5)

    // Semantic Phase / Interval Accents
    static let iceBlue = Color(hex: 0x38BDF8)     // Warm-Up / Cool-Down
    static let mint = Color(hex: 0x10B981)        // Easy Zone 2 Jog
    static let amber = Color(hex: 0xF59E0B)       // Recovery Walk
    static let violet = Color(hex: 0x8B5CF6)      // Post-Run Strength
    static let danger = Color(hex: 0xEF4444)      // Sharp Pain / End Hold

    // MARK: - Layout
    static let outerPadding: CGFloat = 20
    static let cardPadding: CGFloat = 16
    static let cardRadius: CGFloat = 20
    static let buttonRadius: CGFloat = 14

    // MARK: - Typography
    static func heroTimer(_ size: CGFloat = 64) -> Font {
        .system(size: size, weight: .bold, design: .rounded).monospacedDigit()
    }

    static func metricValue(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .semibold, design: .rounded).monospacedDigit()
    }

    static func title(_ size: CGFloat = 22) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func headline() -> Font {
        .system(size: 17, weight: .semibold, design: .rounded)
    }

    static func body() -> Font {
        .system(size: 15, weight: .regular, design: .default)
    }

    static func caption() -> Font {
        .system(size: 12, weight: .semibold, design: .rounded)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct SZCardModifier: ViewModifier {
    var padding: CGFloat = SZTheme.cardPadding

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(SZTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: SZTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SZTheme.cardRadius, style: .continuous)
                    .strokeBorder(SZTheme.border, lineWidth: 1)
            )
    }
}

extension View {
    func szCard(padding: CGFloat = SZTheme.cardPadding) -> some View {
        modifier(SZCardModifier(padding: padding))
    }
}

struct SZPrimaryButtonStyle: ButtonStyle {
    var accent: Color = SZTheme.mint

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(SZTheme.headline())
            .foregroundStyle(SZTheme.background)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(accent.opacity(configuration.isPressed ? 0.8 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SZSecondaryButtonStyle: ButtonStyle {
    var tint: Color = SZTheme.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(SZTheme.headline())
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(SZTheme.surfaceElevated.opacity(configuration.isPressed ? 0.7 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SZTheme.buttonRadius, style: .continuous)
                    .strokeBorder(SZTheme.border, lineWidth: 1)
            )
    }
}
