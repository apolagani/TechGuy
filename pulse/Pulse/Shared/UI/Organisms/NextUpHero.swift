import SwiftUI

/// "Next Up" hero (PRD §5.2) — the one card a member checks daily, so it
/// gets the full treatment: elevated glass + device-tilt specular.
struct NextUpHero: View {
    var event: Event
    var rsvpStatus: RSVPStatus?

    var body: some View {
        GlassCard(variant: .elevated, tilt: true) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack {
                    Label("NEXT UP", systemImage: "bolt.fill")
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.fblaGold)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(Fmt.countdown(to: event.start))
                        .font(DS.Typo.caption.weight(.bold))
                        .foregroundStyle(DS.Palette.accentCyan)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(DS.Palette.accentCyan.opacity(0.12), in: Capsule())
                }
                Text(event.title)
                    .font(DS.Typo.title)
                    .foregroundStyle(DS.Palette.textPrimary)
                    .lineLimit(2)
                Text(Fmt.eventRange(event.start, event.end))
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                HStack(spacing: 6) {
                    Chip(text: event.category.label, symbol: event.category.symbol,
                         tint: DS.categoryColor(event.category))
                    if let location = event.location {
                        Label(location, systemImage: "mappin.and.ellipse")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.textTertiary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if rsvpStatus == .going {
                        Chip(text: "Going", symbol: "checkmark", tint: DS.Palette.success, filled: true)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Next up: \(event.title), \(Fmt.countdown(to: event.start)), \(Fmt.eventRange(event.start, event.end))")
        .accessibilityHint("Opens event details")
    }
}
