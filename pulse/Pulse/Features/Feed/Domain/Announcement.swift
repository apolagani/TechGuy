import Foundation

enum PostKind: String, Codable, Sendable {
    case announcement
    case article
    case photos
}

struct Comment: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var authorId: String
    var text: String
    var createdAt: Date
}

struct Announcement: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var kind: PostKind
    var authorId: String
    var chapterId: String?
    var scope: EventScope
    var title: String?
    var body: String
    /// Pre-computed summary chip shown above long articles. In production
    /// this would come from an LLM endpoint; the demo backend generates it
    /// deterministically (PRD §5.4 allows mocking the summary).
    var tldr: String?
    /// Seeds for generated carousel art (photos posts) — keeps the demo
    /// fully offline and free of third-party imagery.
    var photoSeeds: [UInt64]
    var createdAt: Date
    var pinned: Bool
    var reactionCount: Int
    var comments: [Comment]
    /// Set when the post mirrors an external social feed (e.g. the @FBLA
    /// X timeline rendered as cards — PRD §5.5).
    var sourcePlatform: SocialPlatform?
}

enum FeedFilter: String, CaseIterable, Identifiable, Sendable {
    case all, myChapter, state, national, following

    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "All"
        case .myChapter: return "My Chapter"
        case .state: return "State"
        case .national: return "National"
        case .following: return "Following"
        }
    }
}

protocol FeedRepository: Sendable {
    /// Pages are zero-based; an empty result means the end of the feed.
    func posts(filter: FeedFilter, page: Int, viewer: ViewerContext) async throws -> [Announcement]
    func post(id: String) async throws -> Announcement?
    /// `delta` is +1/-1 so the call is idempotent-friendly and replayable.
    func react(postId: String, delta: Int) async throws
    func setPinned(postId: String, pinned: Bool) async throws
    func externalPosts(platform: SocialPlatform) async throws -> [Announcement]
}

/// Who is asking — lets the repository resolve "My Chapter"/"Following"
/// without the domain layer knowing about session storage.
struct ViewerContext: Hashable, Sendable {
    var memberId: String
    var chapterId: String
    var state: String
    var followedMemberIds: Set<String>
}
