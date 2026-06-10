import SwiftUI
import SwiftData

@main
struct PulseApp: App {
    private let container: ModelContainer
    @State private var model: AppModel

    init() {
        let container = Persistence.container()
        self.container = container
        _model = State(initialValue: AppModel(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootGate()
                .environment(model)
                .modelContainer(container)
                // Dark is the design's home (PRD §7); system mode is opt-in.
                .preferredColorScheme(model.settings.followSystemAppearance ? nil : .dark)
                .tint(DS.Palette.fblaBlueLight)
                // Dynamic Type supported up to ~1.4× (PRD §10.1) — larger
                // sizes break card layouts, so we cap rather than clip.
                .dynamicTypeSize(.xSmall ... .accessibility1)
                .task { await model.bootstrap() }
        }
    }
}

/// Boot → onboarding → main app, with toast + celebration overlays above
/// everything (achievements can fire from any screen, including onboarding).
struct RootGate: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            if model.isBootstrapping {
                ZStack {
                    DS.backgroundGradient.ignoresSafeArea()
                    PulseSpinner(size: 54)
                }
                .transition(.opacity)
            } else if !model.hasOnboarded {
                OnboardingFlow()
                    .transition(.opacity)
            } else {
                RootView()
                    .transition(.opacity)
            }

            ToastOverlay(toast: model.toasts.current)

            if let achievement = model.presentedCelebration {
                AchievementCelebrationView(achievement: achievement) {
                    model.dismissCelebration()
                }
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .animation(DS.Spring.soft, value: model.isBootstrapping)
        .animation(DS.Spring.soft, value: model.hasOnboarded)
        .animation(DS.Spring.standard, value: model.presentedCelebration?.id)
    }
}

/// Five tabs behind a custom floating glass bar. Tabs render in a ZStack
/// (not a switch) so each keeps scroll position and view-model state alive
/// across switches.
struct RootView: View {
    @State private var selection: AppTab = .feed

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(AppTab.allCases) { tab in
                tabRoot(tab)
                    .opacity(selection == tab ? 1 : 0)
                    .allowsHitTesting(selection == tab)
                    .accessibilityHidden(selection != tab)
            }
            FrostedTabBar(selection: $selection)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    @ViewBuilder
    private func tabRoot(_ tab: AppTab) -> some View {
        switch tab {
        case .feed:
            NavigationStack { FeedScreen() }
        case .events:
            NavigationStack {
                EventsScreen()
                    .navigationDestination(for: Event.self) { EventDetailScreen(event: $0) }
            }
        case .resources:
            NavigationStack { ResourcesScreen() }
        case .community:
            NavigationStack {
                CommunityScreen()
                    .navigationDestination(for: Member.self) { MemberDetailScreen(member: $0) }
            }
        case .profile:
            NavigationStack { ProfileScreen() }
        }
    }
}
