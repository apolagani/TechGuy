import SwiftUI
import CoreImage.CIFilterBuiltins

/// In-person networking card (PRD §5.1): QR encodes a pulse:// profile URI.
/// Built on CoreImage's QR generator — zero third-party dependencies.
struct QRCardView: View {
    var member: Member

    var body: some View {
        GlassCard(variant: .elevated, tilt: true) {
            VStack(spacing: DS.Spacing.md) {
                HStack(spacing: DS.Spacing.sm) {
                    AvatarView(name: member.name, seed: member.avatarSeed, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(member.name)
                            .font(DS.Typo.body.weight(.semibold))
                            .foregroundStyle(DS.Palette.textPrimary)
                        Text("\(member.state) · \(member.grade.label)")
                            .font(DS.Typo.caption)
                            .foregroundStyle(DS.Palette.textSecondary)
                    }
                    Spacer()
                    PulseMark(size: 26)
                }

                if let qr = Self.qrImage(for: "pulse://member/\(member.id)") {
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 168, height: 168)
                        .padding(10)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                        .accessibilityLabel("QR code for your member profile")
                }

                Text("Scan to connect at conference")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    static func qrImage(for string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
