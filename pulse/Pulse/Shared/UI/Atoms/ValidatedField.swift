import SwiftUI

/// Form field with inline validation. The error is owned by the caller's
/// view-model (validators live in /Validation); this view renders it, marks
/// the border, and announces changes to VoiceOver (WCAG 4.1.3).
struct ValidatedField: View {
    var label: String
    @Binding var text: String
    var placeholder = ""
    var error: String?
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var capitalization: TextInputAutocapitalization = .words
    var axis: Axis = .horizontal

    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textSecondary)

            TextField(placeholder, text: $text, axis: axis)
                .font(DS.Typo.body)
                .foregroundStyle(DS.Palette.textPrimary)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled(keyboard == .emailAddress)
                .focused($focused)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, 12)
                .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: 1.2)
                )

            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.danger)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(DS.Spring.standard, value: error)
        .onChange(of: error) { old, new in
            if let new, old != new {
                A11y.announce(new)
                Haptics.warning()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityValue(error == nil ? text : "\(text). Error: \(error!)")
    }

    private var borderColor: Color {
        if error != nil { return DS.Palette.danger.opacity(0.8) }
        return focused ? DS.Palette.fblaBlueLight.opacity(0.8) : DS.Palette.glassEdge
    }
}
