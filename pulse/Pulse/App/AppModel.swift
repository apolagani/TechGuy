import Foundation
import SwiftData
import Observation

/// Root session model: current member, streak, achievements, toasts, and the
/// celebration queue. Injected app-wide via .environment(); feature
/// view-models receive it plus the repositories they need.
@MainActor
@Observable
final class AppModel {
    let settings = AppSettings()
    let toasts = ToastCenter()
    let repos: Repos
    let container: ModelContainer

    private(set) var isBootstrapping = true
    private(set) var hasOnboarded = false
    private(set) var currentUser: Member?
    private(set) var myChapter: Chapter?
    private(set) var streak = StreakState()
    private(set) var earned: [Achievement] = []
    private(set) var presentedCelebration: Achievement?
    private var celebrationQueue: [Achievement] = []

    var context: ModelContext { container.mainContext }

    init(container: ModelContainer, repos: Repos = .mock()) {
        self.container = container
        self.repos = repos
    }

    // MARK: Lifecycle

    func bootstrap() async {
        defer { isBootstrapping = false }
        Haptics.isEnabled = settings.hapticsEnabled
        if settings.simulateFailures {
            await MockBackend.shared.setSimulateFailures(true)
        }

        loadAchievements()
        if let profile = storedProfile() {
            hasOnboarded = true
            currentUser = profile.asMember
            myChapter = try? await repos.members.chapter(id: profile.chapterId)
            advanceStreak()
            ensureSessionToken()
        }
    }

    func completeOnboarding(profile: PersistedProfile) async {
        context.insert(profile)
        try? context.save()
        currentUser = profile.asMember
        hasOnboarded = true
        ensureSessionToken()
        myChapter = try? await repos.members.chapter(id: profile.chapterId)
        advanceStreak()
        award(.foundingPulse)
    }

    func refreshUserFromStore() {
        guard let profile = storedProfile() else { return }
        currentUser = profile.asMember
        let chapterId = profile.chapterId
        Task { myChapter = try? await repos.members.chapter(id: chapterId) }
    }

    /// Wipes everything user-owned — demo reset between judging sessions.
    func resetDemo() {
        try? context.delete(model: PersistedProfile.self)
        try? context.delete(model: PersistedRSVP.self)
        try? context.delete(model: PersistedBookmark.self)
        try? context.delete(model: PersistedResourceStat.self)
        try? context.delete(model: PersistedConnection.self)
        try? context.delete(model: PersistedPracticeSession.self)
        try? context.delete(model: PersistedAchievement.self)
        try? context.delete(model: PersistedStreak.self)
        try? context.save()
        Keychain.delete("session.token")
        hasOnboarded = false
        currentUser = nil
        myChapter = nil
        streak = StreakState()
        earned = []
        celebrationQueue = []
        presentedCelebration = nil
    }

    // MARK: Viewer context

    func viewerContext() -> ViewerContext {
        let connections = (try? context.fetch(FetchDescriptor<PersistedConnection>())) ?? []
        return ViewerContext(
            memberId: currentUser?.id ?? "me",
            chapterId: currentUser?.chapterId ?? "",
            state: currentUser?.state ?? "",
            followedMemberIds: Set(connections.compactMap(\.memberId))
        )
    }

    func connectionIds() -> Set<String> {
        let connections = (try? context.fetch(FetchDescriptor<PersistedConnection>())) ?? []
        return Set(connections.compactMap(\.memberId))
    }

    // MARK: Streak

    private func advanceStreak() {
        let stored = storedStreak()
        let next = StreakEngine.advance(stored.state, loginAt: .now)
        stored.state = next
        try? context.save()
        streak = next
        if next.count >= 7 { award(.streakWeek) }
        if next.count >= 30 { award(.streakMonth) }
    }

    // MARK: Achievements

    /// Idempotent: awarding an earned badge is a no-op, so call sites don't
    /// need their own bookkeeping.
    func award(_ kind: AchievementKind) {
        guard !earned.contains(where: { $0.kind == kind }) else { return }
        let achievement = Achievement(kind: kind, earnedAt: .now)
        context.insert(PersistedAchievement(kindRaw: kind.rawValue, earnedAt: achievement.earnedAt))
        try? context.save()
        earned.append(achievement)
        celebrationQueue.append(achievement)
        if presentedCelebration == nil {
            presentNextCelebration()
        }
    }

    func dismissCelebration() {
        presentedCelebration = nil
        guard !celebrationQueue.isEmpty else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            presentNextCelebration()
        }
    }

    private func presentNextCelebration() {
        guard presentedCelebration == nil, !celebrationQueue.isEmpty else { return }
        presentedCelebration = celebrationQueue.removeFirst()
    }

    /// Checks count-based badges that depend on persisted rows.
    func evaluateCountBadges() {
        let connections = (try? context.fetchCount(FetchDescriptor<PersistedConnection>())) ?? 0
        if connections >= 5 { award(.connector) }
        let sessions = (try? context.fetchCount(FetchDescriptor<PersistedPracticeSession>())) ?? 0
        if sessions >= 1 { award(.rehearsalNovice) }
        if sessions >= 5 { award(.rehearsalPro) }
    }

    // MARK: Private fetch helpers

    private func storedProfile() -> PersistedProfile? {
        try? context.fetch(FetchDescriptor<PersistedProfile>()).first
    }

    private func storedStreak() -> PersistedStreak {
        if let existing = try? context.fetch(FetchDescriptor<PersistedStreak>()).first {
            return existing
        }
        let fresh = PersistedStreak()
        context.insert(fresh)
        return fresh
    }

    private func loadAchievements() {
        let rows = (try? context.fetch(FetchDescriptor<PersistedAchievement>())) ?? []
        earned = rows.compactMap { row in
            AchievementKind(rawValue: row.kindRaw).map { Achievement(kind: $0, earnedAt: row.earnedAt) }
        }
        .sorted { $0.earnedAt < $1.earnedAt }
    }

    /// Demo "auth": a device-local opaque token proving the Keychain path —
    /// production would store the Supabase/OAuth session here instead.
    private func ensureSessionToken() {
        if Keychain.get("session.token") == nil {
            Keychain.set(UUID().uuidString, for: "session.token")
        }
    }
}
