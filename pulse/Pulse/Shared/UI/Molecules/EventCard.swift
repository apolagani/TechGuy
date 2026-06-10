import SwiftUI

struct EventCard: View {
    var event: Event
    var rsvpStatus: RSVPStatus?
    var hasConflict: Bool = false

    var body: some View {
        GlassCard(variant: .flat, cornerRadius: DS.Radius.md) {
            HStack(spacing: DS.Spacing.md) {
                VStack(spacing: 2) {
                    Text(Fmt.weekdayShort.string(from: event.start).uppercased())
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.categoryColor(event.category))
                    Text(Calendar.current.component(.day, from: event.start), format: .number)
                        .font(.system(size: 24, weight: .bold).monospacedDigit())
                        .foregroundStyle(DS.Palette.textPrimary)
                    Text(Fmt.monthDay.string(from: event.start).prefix(3).uppercased())
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.textTertiary)
                }
                .frame(width: 52)
                .padding(.vertical, 6)
                .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text(event.title)
                        .font(DS.Typo.body.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                        .lineLimit(2)
                    Text("\(Fmt.time.string(from: event.start)) – \(Fmt.time.string(from: event.end))")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                    HStack(spacing: 6) {
                        Chip(
                            text: event.category.label,
                            symbol: event.category.symbol,
                            tint: DS.categoryColor(event.category)
                        )
                        if hasConflict {
                            Chip(text: "Conflict", symbol: "exclamationmark.triangle.fill", tint: DS.Palette.warning)
                        }
                    }
                }
                Spacer(minLength: 0)
                if let rsvpStatus {
                    Image(systemName: rsvpStatus == .going ? "checkmark.circle.fill" : "star.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(rsvpStatus == .going ? DS.Palette.success : DS.Palette.fblaGold)
                        .accessibilityLabel("RSVP: \(rsvpStatus.label)")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11ySummary)
        .accessibilityHint("Opens event details")
    }

    private var a11ySummary: String {
        var parts = [event.title, event.category.label, Fmt.eventRange(event.start, event.end)]
        if hasConflict { parts.append("Conflicts with another RSVP") }
        if let rsvpStatus { parts.append("RSVP \(rsvpStatus.label)") }
        return parts.joined(separator: ", ")
    }
}
