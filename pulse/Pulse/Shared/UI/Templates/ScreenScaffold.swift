import SwiftUI

/// Template every tab screen sits in: the night gradient, an optional large
/// header, and bottom clearance for the floating tab bar.
struct ScreenScaffold<Content: View, Trailing: View>: View {
    var title: String?
    var subtitle: String? = nil
    @ViewBuilder var content: Content
    @ViewBuilder var trailing: Trailing

    init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
        self.trailing = trailing()
    }

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            VStack(spacing: 0) {
                if let title {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(DS.Typo.display)
                                .foregroundStyle(DS.Palette.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            if let subtitle {
                                Text(subtitle)
                                    .font(DS.Typo.caption)
                                    .foregroundStyle(DS.Palette.textSecondary)
                            }
                        }
                        Spacer()
                        trailing
                    }
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.top, DS.Spacing.xs)
                    .padding(.bottom, DS.Spacing.sm)
                }
                content
            }
        }
    }
}

extension ScreenScaffold where Trailing == EmptyView {
    init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title: title, subtitle: subtitle, content: content, trailing: { EmptyView() })
    }
}

extension View {
    /// Clearance so scrolling content isn't hidden behind the floating bar.
    func tabBarClearance() -> some View {
        safeAreaPadding(.bottom, 92)
    }
}
