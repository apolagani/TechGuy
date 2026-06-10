import UIKit

/// Central haptics dispatcher (PRD §7.4: "every tap: haptic").
/// Routed through one place so the Settings toggle can silence everything
/// and so generators are prepared/reused instead of allocated per tap.
enum Haptics {
    /// Set from AppSettings; defaults on.
    nonisolated(unsafe) static var isEnabled = true

    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()
    private static let select = UISelectionFeedbackGenerator()

    static func tap() {
        guard isEnabled else { return }
        light.impactOccurred()
    }

    static func emphasis() {
        guard isEnabled else { return }
        medium.impactOccurred()
    }

    /// Weighty single hit — achievement medallion "landing" (PRD §11.4).
    static func impact() {
        guard isEnabled else { return }
        rigid.impactOccurred(intensity: 1.0)
    }

    static func success() {
        guard isEnabled else { return }
        notify.notificationOccurred(.success)
    }

    static func warning() {
        guard isEnabled else { return }
        notify.notificationOccurred(.warning)
    }

    static func error() {
        guard isEnabled else { return }
        notify.notificationOccurred(.error)
    }

    static func selection() {
        guard isEnabled else { return }
        select.selectionChanged()
    }
}
