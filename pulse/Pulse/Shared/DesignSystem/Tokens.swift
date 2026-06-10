import SwiftUI

/// Design tokens for the Pulse "Liquid Glass" design system.
/// Single source of truth — no view should hard-code a color, radius,
/// spacing value, or spring curve. (PRD §7.1)
enum DS {

    enum Palette {
        static let fblaBlue = Color(hex: 0x005DAA)       // primary brand
        static let fblaBlueLight = Color(hex: 0x2684D2)  // brand, lifted for dark bg contrast
        static let fblaGold = Color(hex: 0xFFC72C)       // secondary brand
        static let deepNight = Color(hex: 0x0A0E1A)      // background base
        static let midnight = Color(hex: 0x111827)       // surface base
        static let glassWhite = Color.white.opacity(0.08)
        static let glassEdge = Color.white.opacity(0.18)
        static let accentCyan = Color(hex: 0x22D3EE)
        static let accentMagenta = Color(hex: 0xE879F9)
        static let textPrimary = Color(hex: 0xF9FAFB)
        static let textSecondary = Color(hex: 0x9CA3AF)
        static let textTertiary = Color(hex: 0x6B7280)
        static let success = Color(hex: 0x10B981)
        static let warning = Color(hex: 0xF59E0B)
        static let danger = Color(hex: 0xEF4444)
    }

    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 14
        static let lg: CGFloat = 22
        static let xl: CGFloat = 28
        static let full: CGFloat = 999
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    /// Background gradient used by every screen (via `ScreenScaffold`).
    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [Palette.midnight, Palette.deepNight, Palette.deepNight],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Brand gradient for primary buttons and active states.
    static var brandGradient: LinearGradient {
        LinearGradient(
            colors: [Palette.fblaBlueLight, Palette.fblaBlue],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Per-event-category accent colors (Events feature).
    static func categoryColor(_ category: EventCategory) -> Color {
        switch category {
        case .conference: return Palette.fblaGold
        case .competition: return Palette.accentCyan
        case .chapterMeeting: return Palette.fblaBlueLight
        case .deadline: return Palette.danger
        case .webinar: return Palette.accentMagenta
        }
    }
}

extension Color {
    /// `Color(hex: 0x005DAA)` — tokens are authored as hex to stay
    /// byte-identical with the design file and the icon generator script.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
