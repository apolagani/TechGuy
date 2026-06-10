import SwiftUI

/// Empty state: one line of copy, one CTA, never two (PRD §7.5).
struct EmptyStateView: View {
    var symbol: String
    var message: String
    var ctaTitle: String? = nil
    var ctaAction: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floating = false

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(DS.Palette.fblaBlue.opacity(0.15))
                    .frame(width: 86, height: 86)
                Image(systemName: symbol)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(DS.Palette.fblaBlueLight)
            }
            .offset(y: floating ? -5 : 5)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    floating = true
                }
            }

            Text(message)
                .font(DS.Typo.body)
                .foregroundStyle(DS.Palette.textSecondary)
                .multilineTextAlignment(.center)

            if let ctaTitle, let ctaAction {
                Button(ctaTitle, action: ctaAction)
                    .buttonStyle(.pulsePrimary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.xxl)
        .padding(.horizontal, DS.Spacing.lg)
    }
}

struct SectionHeader: View {
    var title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(DS.Typo.title)
                .foregroundStyle(DS.Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(DS.Typo.caption.weight(.semibold))
                    .foregroundStyle(DS.Palette.fblaBlueLight)
            }
        }
        .padding(.horizontal, DS.Spacing.md)
    }
}

struct StatTile: View {
    var value: String
    var label: String
    var tint: Color = DS.Palette.accentCyan

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(label)
                .font(DS.Typo.micro)
                .foregroundStyle(DS.Palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.sm)
        .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

struct StreakBadge: View {
    var count: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(count > 0 ? DS.Palette.fblaGold : DS.Palette.textTertiary)
            Text("\(count)")
                .font(DS.Typo.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(DS.Palette.textPrimary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .glassChrome(cornerRadius: DS.Radius.full)
        .accessibilityLabel("\(count) day streak")
    }
}
