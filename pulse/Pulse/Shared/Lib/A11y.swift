import UIKit

/// VoiceOver announcement helper. Form errors and async state changes are
/// announced (WCAG 4.1.3 Status Messages) — see docs/ACCESSIBILITY_AUDIT.md.
enum A11y {
    static func announce(_ message: String) {
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    static func screenChanged(focus: Any? = nil) {
        UIAccessibility.post(notification: .screenChanged, argument: focus)
    }
}
