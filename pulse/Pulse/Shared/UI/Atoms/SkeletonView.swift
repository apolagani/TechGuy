import SwiftUI

/// Loading placeholder with a drifting sheen (PRD §7.4: skeletons, no
/// spinners). Under Reduce Motion the sheen freezes to a static tint.
struct SkeletonBlock: View {
    var height: CGFloat = 16
    var cornerRadius: CGFloat = DS.Radius.sm
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(DS.Palette.glassWhite)
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.12), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.6)
                        .offset(x: phase * geo.size.width * 1.6)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .frame(height: height)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
            .accessibilityHidden(true)
    }
}

/// Card-shaped skeleton used by feed/events/resources first loads.
struct SkeletonCard: View {
    var body: some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                HStack(spacing: DS.Spacing.sm) {
                    SkeletonBlock(height: 40, cornerRadius: 20).frame(width: 40)
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonBlock(height: 12).frame(width: 130)
                        SkeletonBlock(height: 10).frame(width: 80)
                    }
                }
                SkeletonBlock(height: 12)
                SkeletonBlock(height: 12).frame(width: 220)
            }
        }
        .accessibilityLabel("Loading content")
    }
}
