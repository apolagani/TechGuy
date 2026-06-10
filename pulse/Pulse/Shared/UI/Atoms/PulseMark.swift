import SwiftUI

/// The Pulse mark — FBLA-blue diamond crossed by a radar wave with a leading
/// dot. One drawing, reused everywhere the rubric looks for icon integration
/// (PRD §12): app icon (scripts/generate_appicon.mjs renders the same math),
/// loading spinner, tab indicator, achievement frames, share watermark.
struct PulseMark: View {
    var size: CGFloat = 32
    var showWave: Bool = true

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                .fill(DS.brandGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.10, style: .continuous)
                        .strokeBorder(DS.Palette.fblaGold, lineWidth: max(1, size * 0.035))
                )
                .frame(width: size * 0.62, height: size * 0.62)
                .rotationEffect(.degrees(45))

            if showWave {
                PulseWave()
                    .stroke(
                        Color.white,
                        style: StrokeStyle(lineWidth: max(1.2, size * 0.05), lineCap: .round)
                    )
                    .frame(width: size * 0.92, height: size * 0.5)
                Circle()
                    .fill(Color.white)
                    .frame(width: size * 0.11, height: size * 0.11)
                    .shadow(color: DS.Palette.accentCyan, radius: size * 0.08)
                    .offset(x: size * 0.46, y: -size * 0.02)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The radar wave: same curve family as the app icon (sine sweep).
struct PulseWave: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        let amplitude = rect.height * 0.42
        path.move(to: CGPoint(x: rect.minX, y: midY))
        let steps = 36
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let x = rect.minX + t * rect.width
            let y = midY + sin((t - 0.5) * .pi * 2.2) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }
        return path
    }
}

/// Loading indicator (PRD §7.4 bans spinners for *content* loading — use
/// skeletons there; this is for blocking moments like finishing onboarding).
struct PulseSpinner: View {
    var size: CGFloat = 44
    @State private var spinning = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(DS.Palette.glassEdge, lineWidth: 2)
            Circle()
                .trim(from: 0, to: 0.28)
                .stroke(
                    AngularGradient(
                        colors: [DS.Palette.accentCyan, DS.Palette.fblaBlueLight],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(spinning ? 360 : 0))
            PulseMark(size: size * 0.5, showWave: false)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                spinning = true
            }
        }
        .accessibilityLabel("Loading")
    }
}
