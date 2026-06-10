import SwiftUI

struct ResourceRow: View {
    var resource: FBLAResource
    var isBookmarked: Bool
    var isSavedOffline: Bool
    var onBookmark: () -> Void

    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: resource.kind.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DS.Palette.accentCyan)
                .frame(width: 42, height: 42)
                .background(DS.Palette.accentCyan.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(resource.title)
                    .font(DS.Typo.body.weight(.semibold))
                    .foregroundStyle(DS.Palette.textPrimary)
                    .lineLimit(2)
                Text(resource.summary)
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Chip(text: resource.kind.label, tint: DS.Palette.textTertiary)
                    if isSavedOffline {
                        Chip(text: "Saved", symbol: "arrow.down.circle.fill", tint: DS.Palette.success)
                    }
                }
            }
            Spacer()
            Button(action: onBookmark) {
                Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 16))
                    .foregroundStyle(isBookmarked ? DS.Palette.fblaGold : DS.Palette.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
                    .padding(6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isBookmarked ? "Remove bookmark" : "Bookmark \(resource.title)")
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }
}
