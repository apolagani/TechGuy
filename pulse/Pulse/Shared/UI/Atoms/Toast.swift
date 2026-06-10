import SwiftUI
import Observation

@MainActor
@Observable
final class ToastCenter {
    enum Style {
        case info, success, error

        var symbol: String {
            switch self {
            case .info: return "info.circle.fill"
            case .success: return "checkmark.circle.fill"
            case .error: return "exclamationmark.triangle.fill"
            }
        }

        var tint: Color {
            switch self {
            case .info: return DS.Palette.fblaBlueLight
            case .success: return DS.Palette.success
            case .error: return DS.Palette.danger
            }
        }
    }

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var message: String
        var style: Style
    }

    private(set) var current: Toast?
    private var dismissTask: Task<Void, Never>?

    func show(_ message: String, style: Style = .info) {
        dismissTask?.cancel()
        withAnimation(DS.Spring.standard) {
            current = Toast(message: message, style: style)
        }
        switch style {
        case .success: Haptics.success()
        case .error: Haptics.error()
        case .info: Haptics.tap()
        }
        A11y.announce(message)
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            withAnimation(DS.Spring.soft) { self?.current = nil }
        }
    }
}

/// Non-intrusive top toast (rollback messages, confirmations).
struct ToastOverlay: View {
    var toast: ToastCenter.Toast?

    var body: some View {
        VStack {
            if let toast {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: toast.style.symbol)
                        .foregroundStyle(toast.style.tint)
                    Text(toast.message)
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textPrimary)
                        .lineLimit(2)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, 12)
                .glassChrome(cornerRadius: DS.Radius.full)
                .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                .padding(.horizontal, DS.Spacing.lg)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer()
        }
        .animation(DS.Spring.standard, value: toast)
        .allowsHitTesting(false)
    }
}
