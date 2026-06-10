import SwiftUI

/// Seeded particle burst for achievement moments (PRD §6.3). Pure Canvas +
/// TimelineView: positions are closed-form functions of elapsed time (no
/// per-frame state), so it can't fall behind the display link.
struct ParticleBurst: View {
    var startedAt: Date
    var duration: Double = 1.6

    private struct Particle {
        var angle: Double
        var speed: Double
        var size: Double
        var color: Color
        var spin: Double
    }

    private static let palette: [Color] = [
        DS.Palette.fblaGold, DS.Palette.accentCyan, DS.Palette.fblaBlueLight,
        DS.Palette.accentMagenta, .white,
    ]

    private static let particles: [Particle] = {
        var rng = SplitMix64(seed: 0xCE1EB8A7E)
        return (0..<72).map { _ in
            Particle(
                angle: rng.double01() * 2 * .pi,
                speed: 130 + rng.double01() * 290,
                size: 3 + rng.double01() * 6,
                color: palette[rng.int(in: 0...(palette.count - 1))],
                spin: (rng.double01() - 0.5) * 9
            )
        }
    }()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(startedAt)
                guard t >= 0, t <= duration else { return }
                let progress = t / duration
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let gravity = 320.0

                for particle in Self.particles {
                    let distance = particle.speed * t * (1 - 0.35 * progress)
                    let x = center.x + cos(particle.angle) * distance
                    let y = center.y + sin(particle.angle) * distance + 0.5 * gravity * t * t * 0.4
                    let alpha = progress < 0.65 ? 1.0 : max(0, 1 - (progress - 0.65) / 0.35)
                    let side = particle.size * (1 - progress * 0.4)

                    var rect = context
                    rect.translateBy(x: x, y: y)
                    rect.rotate(by: .radians(particle.spin * t))
                    rect.fill(
                        Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side),
                             cornerRadius: side * 0.3),
                        with: .color(particle.color.opacity(alpha))
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Full-screen achievement takeover (PRD §11.4): dim, medallion drops with
/// weighty spring, particle burst, heavy haptic at impact. Reduce Motion
/// gets a calm fade with no particles.
struct AchievementCelebrationView: View {
    var achievement: Achievement
    var onDismiss: () -> Void

    @State private var landed = false
    @State private var burstStart: Date? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }

            if let burstStart, !reduceMotion {
                ParticleBurst(startedAt: burstStart)
            }

            VStack(spacing: DS.Spacing.lg) {
                ZStack {
                    Circle()
                        .strokeBorder(
                            AngularGradient(
                                colors: [DS.Palette.fblaGold, DS.Palette.accentCyan, DS.Palette.fblaGold],
                                center: .center
                            ),
                            lineWidth: 3
                        )
                        .frame(width: 132, height: 132)
                    Circle()
                        .fill(DS.brandGradient)
                        .frame(width: 112, height: 112)
                        .shadow(color: DS.Palette.fblaBlue.opacity(0.8), radius: 30)
                    Image(systemName: achievement.kind.symbol)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white)
                }
                .offset(y: landed || reduceMotion ? 0 : -420)
                .rotation3DEffect(
                    .degrees(landed && !reduceMotion ? 360 : 0),
                    axis: (x: 0, y: 1, z: 0)
                )

                VStack(spacing: DS.Spacing.xs) {
                    Text("Achievement earned")
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.fblaGold)
                        .textCase(.uppercase)
                    Text(achievement.kind.title)
                        .font(DS.Typo.display)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Text(achievement.kind.story)
                        .font(DS.Typo.body)
                        .foregroundStyle(DS.Palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, DS.Spacing.lg)
                }

                Button("Keep going", action: onDismiss)
                    .buttonStyle(.pulsePrimary)
            }
            .padding(DS.Spacing.lg)
        }
        .onAppear {
            if reduceMotion {
                landed = true
                return
            }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.62).delay(0.1)) {
                landed = true
            }
            Task {
                try? await Task.sleep(for: .milliseconds(440))
                Haptics.impact()
                burstStart = Date()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Achievement earned: \(achievement.kind.title). \(achievement.kind.story)")
        .accessibilityAddTraits(.isModal)
    }
}
