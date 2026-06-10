import SwiftUI

/// Deterministic "photo" placeholder for carousel posts and the Instagram
/// grid: a seeded gradient field with drifting glass discs and the diamond
/// motif. Original generated art — no stock photos, no licensing risk.
struct GeneratedArt: View {
    var seed: UInt64
    var cornerRadius: CGFloat = DS.Radius.md

    var body: some View {
        Canvas { context, size in
            var rng = SplitMix64(seed: seed)
            let palettes: [[Color]] = [
                [DS.Palette.fblaBlue, DS.Palette.accentCyan],
                [DS.Palette.fblaBlue, DS.Palette.accentMagenta],
                [Color(hex: 0x0E7490), DS.Palette.fblaBlueLight],
                [Color(hex: 0x7C3AED), DS.Palette.fblaBlue],
                [DS.Palette.fblaGold, Color(hex: 0xD97706)],
            ]
            let palette = palettes[Int(seed % UInt64(palettes.count))]
            let rect = CGRect(origin: .zero, size: size)
            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [palette[0], palette[1].opacity(0.7), DS.Palette.deepNight]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: size.width, y: size.height)
                )
            )
            for _ in 0..<5 {
                let r = size.width * (0.08 + rng.double01() * 0.22)
                let x = rng.double01() * size.width
                let y = rng.double01() * size.height
                let circle = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                context.fill(circle, with: .color(.white.opacity(0.05 + rng.double01() * 0.08)))
                context.stroke(circle, with: .color(.white.opacity(0.10)), lineWidth: 1)
            }
            // Diamond motif, echoing the brand mark.
            let d = size.width * 0.16
            let cx = size.width * (0.25 + rng.double01() * 0.5)
            let cy = size.height * (0.3 + rng.double01() * 0.4)
            var diamond = Path()
            diamond.move(to: CGPoint(x: cx, y: cy - d))
            diamond.addLine(to: CGPoint(x: cx + d, y: cy))
            diamond.addLine(to: CGPoint(x: cx, y: cy + d))
            diamond.addLine(to: CGPoint(x: cx - d, y: cy))
            diamond.closeSubpath()
            context.fill(diamond, with: .color(.white.opacity(0.14)))
            context.stroke(diamond, with: .color(DS.Palette.fblaGold.opacity(0.55)), lineWidth: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityLabel("Chapter photo")
    }
}
