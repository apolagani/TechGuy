import SwiftUI

/// Deterministic gradient avatar with initials. No remote images anywhere in
/// the demo: launches are instant, the app is fully offline, and there are
/// zero third-party photo licenses to clear (docs/CITATIONS.md).
struct AvatarView: View {
    var name: String
    var seed: UInt64
    var size: CGFloat = 44
    /// Real photo data (current user only) overrides the generated gradient.
    var imageData: Data? = nil
    var showRing: Bool = false

    private static let gradientPool: [[Color]] = [
        [DS.Palette.fblaBlueLight, DS.Palette.fblaBlue],
        [DS.Palette.accentCyan, DS.Palette.fblaBlue],
        [DS.Palette.accentMagenta, DS.Palette.fblaBlue],
        [DS.Palette.fblaGold, Color(hex: 0xB97A09)],
        [Color(hex: 0x34D399), Color(hex: 0x0E7490)],
        [Color(hex: 0xF472B6), Color(hex: 0x7C3AED)],
    ]

    var body: some View {
        ZStack {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                let colors = Self.gradientPool[Int(seed % UInt64(Self.gradientPool.count))]
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(Fmt.initials(name))
                    .font(.system(size: size * 0.38, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            if showRing {
                Circle().strokeBorder(DS.Palette.fblaGold, lineWidth: max(1.5, size * 0.04))
            } else {
                Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            }
        }
        .accessibilityHidden(true)
    }
}
