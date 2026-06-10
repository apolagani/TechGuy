import SwiftUI

/// Type scale (PRD §7.1). SF Pro is the iOS system font, so we use
/// `Font.system` — this gives us Dynamic Type for free and avoids
/// shipping licensed font files (see docs/CITATIONS.md).
extension DS {
    enum Typo {
        /// 34pt display — scales with the Large Title text style.
        static let display = Font.system(size: 34, weight: .bold, design: .default)
        /// 22pt titles — scales with Title 2.
        static let title = Font.system(size: 22, weight: .semibold)
        /// 17pt body.
        static let body = Font.system(size: 17, weight: .regular)
        /// 15pt secondary body.
        static let subBody = Font.system(size: 15, weight: .regular)
        /// 13pt captions and metadata.
        static let caption = Font.system(size: 13, weight: .medium)
        /// 11pt chips and badges.
        static let micro = Font.system(size: 11, weight: .semibold)

        /// Monospaced digits for timers and counters so they don't jitter.
        static let timer = Font.system(size: 44, weight: .bold).monospacedDigit()
    }
}

enum PulseTextStyle {
    case display, title, body, subBody, caption, micro

    var font: Font {
        switch self {
        case .display: return DS.Typo.display
        case .title: return DS.Typo.title
        case .body: return DS.Typo.body
        case .subBody: return DS.Typo.subBody
        case .caption: return DS.Typo.caption
        case .micro: return DS.Typo.micro
        }
    }

    var color: Color {
        switch self {
        case .display, .title, .body: return DS.Palette.textPrimary
        case .subBody: return DS.Palette.textSecondary
        case .caption, .micro: return DS.Palette.textSecondary
        }
    }
}

extension View {
    func pulseText(_ style: PulseTextStyle) -> some View {
        font(style.font).foregroundStyle(style.color)
    }
}
