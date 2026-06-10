import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case feed, events, resources, community, profile

    var id: String { rawValue }

    var label: String {
        switch self {
        case .feed: return "Feed"
        case .events: return "Events"
        case .resources: return "Resources"
        case .community: return "Community"
        case .profile: return "Profile"
        }
    }

    var symbol: String {
        switch self {
        case .feed: return "newspaper"
        case .events: return "calendar"
        case .resources: return "books.vertical"
        case .community: return "person.3"
        case .profile: return "person.crop.circle"
        }
    }
}

/// Floating frosted tab bar (PRD §7.3): detached from the bottom edge,
/// glowing pill springs between active tabs, icons morph line → filled.
struct FrostedTabBar: View {
    @Binding var selection: AppTab
    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = tab == selection
                Button {
                    guard !isSelected else { return }
                    Haptics.selection()
                    withAnimation(DS.Spring.snappy) { selection = tab }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol)
                            .symbolVariant(isSelected ? .fill : .none)
                            .font(.system(size: 19, weight: .medium))
                        Text(tab.label)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(isSelected ? Color.white : DS.Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                                .fill(DS.brandGradient)
                                .shadow(color: DS.Palette.fblaBlue.opacity(0.8), radius: 12, y: 2)
                                .matchedGeometryEffect(id: "active-pill", in: pillNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(6)
        .glassChrome(cornerRadius: DS.Radius.xl)
        .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.lg)   // floats off the bottom edge
        .accessibilityElement(children: .contain)
    }
}
