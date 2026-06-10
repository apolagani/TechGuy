import SwiftUI

enum PulseButtonKind {
    case primary    // brand gradient fill
    case glass      // glass chrome
    case quiet      // text-only
    case destructive
}

/// Standard button treatment: haptic on press, springy 0.96 press scale
/// (PRD §7.4 — spring physics, never linear).
struct PulseButtonStyle: ButtonStyle {
    var kind: PulseButtonKind = .primary
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.Typo.body.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, 13)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(background(pressed: configuration.isPressed))
            .clipShape(Capsule())
            .overlay {
                if kind == .glass {
                    Capsule().strokeBorder(DS.Palette.glassEdge, lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(DS.Spring.snappy, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }

    private var foreground: Color {
        switch kind {
        case .primary, .destructive: return .white
        case .glass: return DS.Palette.textPrimary
        case .quiet: return DS.Palette.fblaBlueLight
        }
    }

    @ViewBuilder
    private func background(pressed: Bool) -> some View {
        switch kind {
        case .primary:
            DS.brandGradient.opacity(pressed ? 0.85 : 1)
        case .glass:
            Color.clear.background(.ultraThinMaterial)
        case .quiet:
            Color.clear
        case .destructive:
            DS.Palette.danger.opacity(pressed ? 0.8 : 0.92)
        }
    }
}

extension ButtonStyle where Self == PulseButtonStyle {
    static var pulsePrimary: PulseButtonStyle { PulseButtonStyle(kind: .primary) }
    static var pulseGlass: PulseButtonStyle { PulseButtonStyle(kind: .glass) }
    static var pulseQuiet: PulseButtonStyle { PulseButtonStyle(kind: .quiet) }
}
