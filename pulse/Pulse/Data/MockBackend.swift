import Foundation

struct BackendError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// The demo "server": an actor holding the seeded world behind simulated
/// network latency. Repositories talk to this exactly as they would to a
/// remote API — same async signatures, same failure modes — so swapping in
/// a real backend changes the Data layer only (see docs/API_CONTRACT.md).
///
/// Settings → Developer can enable deterministic failure injection, which is
/// how we demo optimistic-update rollback live to judges.
actor MockBackend {
    static let shared = MockBackend()

    private(set) var world: World
    private var mutationCount = 0
    var simulateFailures = false

    init(now: Date = .now) {
        world = SeedFactory.build(now: now)
    }

    func setSimulateFailures(_ enabled: Bool) {
        simulateFailures = enabled
        mutationCount = 0
    }

    private func latency() async {
        try? await Task.sleep(for: .milliseconds(180))
    }

    /// Every 3rd mutation fails while injection is on — deterministic, so the
    /// demo script can rely on it.
    private func failPointForMutation() throws {
        mutationCount += 1
        if simulateFailures && mutationCount % 3 == 0 {
            throw BackendError(message: "Network dropped (simulated). Your change was rolled back.")
        }
    }

    // MARK: Reads

    func chapters() async -> [Chapter] {
        await latency()
        return world.chapters
    }

    func members() async -> [Member] {
        await latency()
        return world.members
    }

    func events() async -> [Event] {
        await latency()
        return world.events
    }

    func resources() async -> [FBLAResource] {
        await latency()
        return world.resources
    }

    func posts(filter: FeedFilter, page: Int, pageSize: Int, viewer: ViewerContext) async -> [Announcement] {
        await latency()
        let filtered: [Announcement]
        switch filter {
        case .all:
            filtered = world.posts
        case .myChapter:
            filtered = world.posts.filter { $0.chapterId == viewer.chapterId }
        case .state:
            let stateChapterIds = Set(world.chapters.filter { $0.state == viewer.state }.map(\.id))
            filtered = world.posts.filter {
                ($0.chapterId.map(stateChapterIds.contains) ?? false) || $0.scope == .state
            }
        case .national:
            filtered = world.posts.filter { $0.scope == .national }
        case .following:
            filtered = world.posts.filter { viewer.followedMemberIds.contains($0.authorId) }
        }
        // Pinned posts float to the top of page 0 only.
        let ordered = filtered.sorted {
            if $0.pinned != $1.pinned { return $0.pinned }
            return $0.createdAt > $1.createdAt
        }
        let startIndex = page * pageSize
        guard startIndex < ordered.count else { return [] }
        return Array(ordered[startIndex..<min(startIndex + pageSize, ordered.count)])
    }

    func post(id: String) async -> Announcement? {
        await latency()
        return world.posts.first { $0.id == id }
    }

    func externalPosts(platform: SocialPlatform) async -> [Announcement] {
        await latency()
        return world.externalPosts[platform] ?? []
    }

    // MARK: Mutations

    func react(postId: String, delta: Int) async throws {
        await latency()
        try failPointForMutation()
        guard let index = world.posts.firstIndex(where: { $0.id == postId }) else {
            throw BackendError(message: "That post no longer exists.")
        }
        world.posts[index].reactionCount = max(0, world.posts[index].reactionCount + delta)
    }

    func setPinned(postId: String, pinned: Bool) async throws {
        await latency()
        try failPointForMutation()
        guard let index = world.posts.firstIndex(where: { $0.id == postId }) else {
            throw BackendError(message: "That post no longer exists.")
        }
        world.posts[index].pinned = pinned
    }
}
