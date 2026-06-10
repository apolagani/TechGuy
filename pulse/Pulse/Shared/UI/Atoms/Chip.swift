import SwiftUI

/// Small capsule label: skills, filters, post badges.
struct Chip: View {
    var text: String
    var symbol: String? = nil
    var tint: Color = DS.Palette.fblaBlueLight
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 10, weight: .bold))
            }
            Text(text).font(DS.Typo.micro)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .foregroundStyle(filled ? Color.white : tint)
        .background(filled ? tint : tint.opacity(0.16), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(filled ? 0 : 0.35), lineWidth: 1))
    }
}

/// Horizontally scrolling, single-select filter row (feed scopes, event
/// scopes, resource categories).
struct FilterChipsBar<Option: Hashable & Identifiable>: View {
    var options: [Option]
    var label: (Option) -> String
    @Binding var selection: Option

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.Spacing.xs) {
                ForEach(options) { option in
                    let isSelected = option == selection
                    Button {
                        Haptics.selection()
                        withAnimation(DS.Spring.standard) { selection = option }
                    } label: {
                        Text(label(option))
                            .font(DS.Typo.caption)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .foregroundStyle(isSelected ? Color.white : DS.Palette.textSecondary)
                            .background(
                                isSelected ? AnyShapeStyle(DS.brandGradient) : AnyShapeStyle(DS.Palette.glassWhite),
                                in: Capsule()
                            )
                            .overlay(Capsule().strokeBorder(
                                isSelected ? Color.clear : DS.Palette.glassEdge, lineWidth: 1
                            ))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label(option))
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, DS.Spacing.md)
        }
    }
}
