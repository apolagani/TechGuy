import SwiftUI

/// The most-used surface in the app (PRD §7.2). Layer recipe:
///   1. system ultra-thin material (real blur of whatever is behind)
///   2. tint gradient — lighter top-left, darker bottom-right
///   3. 1px edge highlight stroke
///   4. specular streak that reacts to device tilt (the "wow" layer)
///   5. soft drop shadow
/// On iOS 26+ (built with the iOS 26 SDK) layers 1–3 are replaced by the
/// system Liquid Glass effect so the app inherits Apple's native material.
enum GlassVariant {
    case standard
    /// Stronger shadow + slightly brighter edge, for hero cards.
    case elevated
    /// No shadow, for cards nested inside other glass.
    case flat
}

struct GlassCard<Content: View>: View {
    var variant: GlassVariant = .standard
    var cornerRadius: CGFloat = DS.Radius.lg
    /// Enables the device-tilt specular reaction. Off by default; turn it on
    /// for hero surfaces only — every active consumer keeps CoreMotion alive.
    var tilt: Bool = false
    var contentPadding: CGFloat = DS.Spacing.md
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        content
            .padding(contentPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                GlassBackground(
                    cornerRadius: cornerRadius,
                    variant: variant,
                    tilt: tilt,
                    reduceTransparency: reduceTransparency
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: .black.opacity(variant == .flat ? 0 : 0.4),
                radius: variant == .elevated ? 28 : 24,
                x: 0,
                y: variant == .flat ? 0 : 12
            )
    }
}

private struct GlassBackground: View {
    let cornerRadius: CGFloat
    let variant: GlassVariant
    let tilt: Bool
    let reduceTransparency: Bool

    var body: some View {
        ZStack {
            if reduceTransparency {
                // Accessibility: solid surface when the user asks for it.
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(DS.Palette.midnight)
            } else {
                nativeOrLayeredGlass
            }
            if tilt && !reduceTransparency {
                SpecularStreak(cornerRadius: cornerRadius)
            }
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    variant == .elevated
                        ? DS.Palette.glassEdge.opacity(1.4)
                        : DS.Palette.glassEdge,
                    lineWidth: 1
                )
        }
    }

    @ViewBuilder
    private var nativeOrLayeredGlass: some View {
        // Double gate: `#if swift(>=6.2)` keeps this compiling on Xcode < 26
        // (no iOS 26 SDK), `#available` keeps it safe at runtime on iOS 17–25.
        #if swift(>=6.2)
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.clear)
                .glassEffect(
                    .regular.tint(DS.Palette.glassWhite),
                    in: .rect(cornerRadius: cornerRadius)
                )
        } else {
            layeredGlass
        }
        #else
        layeredGlass
        #endif
    }

    private var layeredGlass: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay {
                // PRD layer 2: directional tint.
                LinearGradient(
                    colors: [Color.white.opacity(0.10), Color.black.opacity(0.18)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
    }
}

/// PRD layer 4: a diagonal highlight band that drifts with device attitude,
/// reading as light catching the glass.
private struct SpecularStreak: View {
    let cornerRadius: CGFloat
    @State private var motion = MotionTilt.shared

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.30),
                    .init(color: .white.opacity(0.16), location: 0.48),
                    .init(color: .white.opacity(0.05), location: 0.55),
                    .init(color: .clear, location: 0.72),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .offset(x: motion.x * w * 0.35, y: motion.y * 24)
            .animation(DS.Spring.soft, value: motion.x)
        }
        .allowsHitTesting(false)
        .onAppear { MotionTilt.shared.attach() }
        .onDisappear { MotionTilt.shared.detach() }
    }
}

extension View {
    /// Wraps any view in standard glass without the card container semantics.
    func glassChrome(cornerRadius: CGFloat = DS.Radius.md) -> some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(DS.Palette.glassEdge, lineWidth: 1)
            )
    }
}
