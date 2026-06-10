import SwiftUI

/// Live rehearsal waveform: mirrored bars from the recorder's rolling level
/// window, cyan→magenta gradient. Pure Canvas — redraws only when `levels`
/// changes (~20 Hz while recording).
struct WaveformView: View {
    var levels: [Float]
    var active: Bool

    var body: some View {
        Canvas { context, size in
            guard !levels.isEmpty else { return }
            let barWidth = size.width / CGFloat(levels.count)
            let midY = size.height / 2
            for (index, raw) in levels.enumerated() {
                let level = CGFloat(max(0.03, min(1, raw)))
                let height = max(3, level * size.height * 0.92)
                let x = CGFloat(index) * barWidth
                let rect = CGRect(
                    x: x + barWidth * 0.18,
                    y: midY - height / 2,
                    width: barWidth * 0.64,
                    height: height
                )
                let t = Double(index) / Double(levels.count)
                let color = Color(
                    hue: 0.52 + t * 0.28,           // cyan → magenta sweep
                    saturation: 0.75,
                    brightness: active ? 0.95 : 0.45
                )
                context.fill(
                    Path(roundedRect: rect, cornerRadius: rect.width / 2),
                    with: .color(color.opacity(active ? 0.95 : 0.5))
                )
            }
        }
        .accessibilityLabel(active ? "Recording level meter" : "Recording paused")
    }
}
