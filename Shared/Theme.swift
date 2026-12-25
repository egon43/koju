import SwiftUI

// MARK: - Colors

/// Palette: soft gray paper, white cards, #2B2B2B ink, grays. Always light — the app has no dark mode.
/// Orange (`primary`) is used sparingly — only for the single most important thing on screen.
extension Color {
    static let paper = Color(hex: 0xF4F4F4)
    static let surface = Color(hex: 0xFFFFFF)
    static let surfaceStrong = Color(hex: 0xDADADA)
    static let ink = Color(hex: 0x2B2B2B)
    static let inkSecondary = Color(hex: 0x707070)
    /// Text/icons placed on an `ink` background.
    static let onInk = Color(hex: 0xFFFFFF)
    /// #FFD45C — the same yellow as the doodles' accent, so the illustrations and UI match exactly.
    /// Used for "bus leaves in X min", the widget and the app icon. Nothing else.
    /// Never use it for text on white: the contrast is too low. Use it as a fill under `onPrimary`.
    static let primary = Color(hex: 0xFFD45C)
    /// Text on `primary`. Dark, because white on yellow is unreadable.
    static let onPrimary = Color(hex: 0x2B2B2B)

    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Typography

/// Hanken Grotesk (SIL OFL), a free alternative to Neue Montreal.
/// To switch typefaces (e.g. a licensed PP Neue Montreal), replace the files in Shared/Fonts,
/// update UIAppFonts in both Info.plists and change the PostScript names here.
enum Typeface {
    static let regular = "HankenGrotesk-Regular"
    static let medium = "HankenGrotesk-Medium"
    static let semibold = "HankenGrotesk-SemiBold"
    static let bold = "HankenGrotesk-Bold"
    static let heavy = "HankenGrotesk-ExtraBold"
}

/// All sizes scale with Dynamic Type.
extension Font {
    static let kojuDisplay = Font.custom(Typeface.heavy, size: 64, relativeTo: .largeTitle)
    static let kojuTitle = Font.custom(Typeface.bold, size: 36, relativeTo: .largeTitle)
    static let kojuHeadline = Font.custom(Typeface.bold, size: 28, relativeTo: .title)
    static let kojuSubheadline = Font.custom(Typeface.semibold, size: 22, relativeTo: .title2)
    static let kojuBody = Font.custom(Typeface.regular, size: 20, relativeTo: .title3)
    static let kojuButton = Font.custom(Typeface.semibold, size: 19, relativeTo: .title3)
    static let kojuLabel = Font.custom(Typeface.medium, size: 15, relativeTo: .subheadline)
    static let kojuBadge = Font.custom(Typeface.bold, size: 20, relativeTo: .title3)

    /// Fixed-size variant for widgets and Live Activities.
    static func koju(_ name: String, _ size: CGFloat) -> Font {
        .custom(name, fixedSize: size)
    }
}

// MARK: - Components

/// Black pill — the one thing to press.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.kojuButton)
            .foregroundStyle(Color.onInk)
            .frame(maxWidth: .infinity, minHeight: 60)
            .padding(.horizontal, 20)
            .background(Capsule().fill(Color.ink))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// White pill — alternatives.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.kojuButton)
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 60)
            .padding(.horizontal, 20)
            .background(Capsule().fill(configuration.isPressed ? Color.surfaceStrong : Color.surface))
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// Small uppercase label above a value, like "VÄLJU PEATUSES".
struct Eyebrow: View {
    private var text: Text
    private var color: Color

    init(text: LocalizedStringKey, color: Color = .inkSecondary) {
        self.text = Text(text)
        self.color = color
    }

    init(verbatim: String, color: Color = .inkSecondary) {
        self.text = Text(verbatim: verbatim)
        self.color = color
    }

    var body: some View {
        text
            .font(.kojuLabel)
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(color)
    }
}
