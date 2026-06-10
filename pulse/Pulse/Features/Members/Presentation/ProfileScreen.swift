import SwiftUI
import SwiftData
import SceneKit

struct ProfileScreen: View {
    @Environment(AppModel.self) private var app
    @State private var showEdit = false
    @State private var showSettings = false
    @State private var showDashboard = false
    @State private var selectedAchievement: Achievement?
    @State private var goingCount = 0
    @State private var connectionCount = 0
    @State private var sessionCount = 0
    @State private var avatarData: Data?

    var body: some View {
        ScreenScaffold(title: "Profile", subtitle: app.currentUser?.email) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    if let user = app.currentUser {
                        hero(user)
                        statsRow
                        cabinetSection
                        if !user.competitiveHistory.isEmpty {
                            historyCard(user)
                        }
                        skillsCard(user)
                        QRCardView(member: user)
                        if user.role == .officer {
                            dashboardCard
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.md)
                .tabBarClearance()
            }
            .scrollIndicators(.hidden)
        } trailing: {
            Button {
                Haptics.tap()
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .frame(width: 38, height: 38)
                    .background(DS.Palette.glassWhite, in: Circle())
            }
            .accessibilityLabel("Settings")
        }
        .onAppear(perform: refreshCounts)
        .sheet(isPresented: $showEdit, onDismiss: { app.refreshUserFromStore(); refreshCounts() }) {
            ProfileEditSheet()
        }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(isPresented: $showDashboard) { DashboardScreen() }
        .sheet(item: $selectedAchievement) { achievement in
            AchievementDetailSheet(achievement: achievement, memberName: app.currentUser?.name ?? "")
        }
    }

    private func hero(_ user: Member) -> some View {
        GlassCard(variant: .elevated, tilt: true) {
            HStack(spacing: DS.Spacing.md) {
                AvatarView(name: user.name, seed: user.avatarSeed, size: 76,
                           imageData: avatarData, showRing: user.role == .officer)
                VStack(alignment: .leading, spacing: 4) {
                    Text(user.name)
                        .font(DS.Typo.title)
                        .foregroundStyle(DS.Palette.textPrimary)
                    if let pronouns = user.pronouns, !pronouns.isEmpty {
                        Text(pronouns)
                            .font(DS.Typo.caption)
                            .foregroundStyle(DS.Palette.textTertiary)
                    }
                    Text("\(app.myChapter?.name ?? "") · \(user.grade.label)")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                    HStack(spacing: 6) {
                        Chip(text: user.role.label,
                             symbol: user.role == .officer ? "checkmark.seal.fill" : "person.fill",
                             tint: user.role == .officer ? DS.Palette.fblaGold : DS.Palette.fblaBlueLight)
                        StreakBadge(count: app.streak.count)
                    }
                }
                Spacer()
            }
            HStack {
                Spacer()
                Button("Edit profile") {
                    showEdit = true
                }
                .buttonStyle(.pulseGlass)
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: DS.Spacing.xs) {
            StatTile(value: "\(goingCount)", label: "Events", tint: DS.Palette.success)
            StatTile(value: "\(connectionCount)", label: "Connections", tint: DS.Palette.accentCyan)
            StatTile(value: "\(sessionCount)", label: "Rehearsals", tint: DS.Palette.accentMagenta)
            StatTile(value: "\(app.earned.count)", label: "Badges", tint: DS.Palette.fblaGold)
        }
    }

    @ViewBuilder
    private var cabinetSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text("TROPHY CABINET")
                .font(DS.Typo.micro)
                .foregroundStyle(DS.Palette.fblaGold)
                .accessibilityAddTraits(.isHeader)
            if app.earned.isEmpty {
                EmptyStateView(
                    symbol: "trophy",
                    message: "Badges land here. RSVP to your first event to start the shelf."
                )
            } else {
                TrophyCabinetView(earned: app.earned) { kind in
                    selectedAchievement = app.earned.first { $0.kind == kind }
                }
            }
        }
    }

    private func historyCard(_ user: Member) -> some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("COMPETITIVE HISTORY")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
                ForEach(user.competitiveHistory, id: \.self) { record in
                    HStack {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(DS.Palette.fblaGold)
                        Text("\(record.eventName) · \(record.level) \(String(record.year))")
                            .font(DS.Typo.caption)
                            .foregroundStyle(DS.Palette.textPrimary)
                        Spacer()
                        if let placement = record.placement {
                            Text("#\(placement)")
                                .font(DS.Typo.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(DS.Palette.accentCyan)
                        }
                    }
                }
            }
        }
    }

    private func skillsCard(_ user: Member) -> some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("SKILLS & GOALS")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
                FlowChips(items: user.skills)
                if !user.lookingFor.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(user.lookingFor) { goal in
                            Chip(text: "Looking for: \(goal.label)", tint: DS.Palette.accentCyan)
                        }
                    }
                }
            }
        }
    }

    private var dashboardCard: some View {
        GlassCard(variant: .elevated) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 24))
                    .foregroundStyle(DS.Palette.fblaGold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chapter Pulse")
                        .font(DS.Typo.body.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                    Text("Officer dashboard: activity, RSVPs, reach.")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(DS.Palette.textTertiary)
            }
        }
        .onTapGesture {
            Haptics.tap()
            showDashboard = true
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Chapter Pulse officer dashboard")
    }

    private func refreshCounts() {
        let rsvps = (try? app.context.fetch(FetchDescriptor<PersistedRSVP>())) ?? []
        goingCount = rsvps.filter { $0.status == .going }.count
        connectionCount = (try? app.context.fetchCount(FetchDescriptor<PersistedConnection>())) ?? 0
        sessionCount = (try? app.context.fetchCount(FetchDescriptor<PersistedPracticeSession>())) ?? 0
        avatarData = (try? app.context.fetch(FetchDescriptor<PersistedProfile>()).first)?.avatarData
    }
}

/// 3D shelf with 2D fallback. Falls back automatically under system Reduce
/// Motion or the in-app "reduce effects" setting — same data, same taps.
struct TrophyCabinetView: View {
    var earned: [Achievement]
    var onSelect: (AchievementKind) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene: SCNScene?
    @State private var builtForCount = -1

    private var useFallback: Bool {
        reduceMotion || app.settings.reduceEffects
    }

    var body: some View {
        Group {
            if useFallback {
                fallbackGrid
            } else {
                SceneKitView(
                    scene: currentScene,
                    allowsCameraControl: true,
                    onTapNode: { name in
                        guard name.hasPrefix("ach|"),
                              let kind = AchievementKind(rawValue: String(name.dropFirst(4)))
                        else { return }
                        Haptics.tap()
                        onSelect(kind)
                    }
                )
                .frame(height: 235)
                .glassChrome(cornerRadius: DS.Radius.lg)
                .accessibilityLabel("3D trophy cabinet with \(earned.count) medallions. Drag to rotate, tap a medallion for its story.")
            }
        }
    }

    private var currentScene: SCNScene {
        if let scene, builtForCount == earned.count {
            return scene
        }
        let fresh = PulseScenes.cabinetScene(earned: earned)
        // Defer state writes out of body evaluation.
        Task { @MainActor in
            scene = fresh
            builtForCount = earned.count
        }
        return fresh
    }

    private var fallbackGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.xs), count: 4),
                  spacing: DS.Spacing.xs) {
            ForEach(earned) { achievement in
                Button {
                    onSelect(achievement.kind)
                } label: {
                    VStack(spacing: 5) {
                        ZStack {
                            Circle()
                                .strokeBorder(DS.Palette.fblaGold.opacity(0.6), lineWidth: 1.5)
                            Circle()
                                .fill(DS.brandGradient)
                                .padding(5)
                            Image(systemName: achievement.kind.symbol)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 58, height: 58)
                        Text(achievement.kind.title)
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(achievement.kind.title)
            }
        }
        .padding(DS.Spacing.sm)
        .glassChrome(cornerRadius: DS.Radius.lg)
    }
}

struct AchievementDetailSheet: View {
    var achievement: Achievement
    var memberName: String

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            VStack(spacing: DS.Spacing.lg) {
                ZStack {
                    Circle()
                        .strokeBorder(DS.Palette.fblaGold, lineWidth: 2)
                        .frame(width: 110, height: 110)
                    Circle()
                        .fill(DS.brandGradient)
                        .frame(width: 94, height: 94)
                    Image(systemName: achievement.kind.symbol)
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(spacing: DS.Spacing.xs) {
                    Text(achievement.kind.title)
                        .font(DS.Typo.display)
                        .foregroundStyle(DS.Palette.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(achievement.kind.story)
                        .font(DS.Typo.body)
                        .foregroundStyle(DS.Palette.textSecondary)
                        .multilineTextAlignment(.center)
                    Text("Earned \(Fmt.monthDay.string(from: achievement.earnedAt))")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textTertiary)
                }
                ShareLink(item: SocialLinker.achievementShareText(
                    title: achievement.kind.title, memberName: memberName
                )) {
                    Label("Share achievement", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.pulsePrimary)
            }
            .padding(DS.Spacing.lg)
        }
        .presentationDetents([.medium])
        .presentationBackground(DS.Palette.deepNight)
    }
}
