import SwiftUI

/// Composition root for data dependencies. Views/view-models receive this via
/// the environment and depend only on the domain protocols inside it —
/// constructor-style dependency injection without a framework.
struct Repos {
    var feed: any FeedRepository
    var events: any EventRepository
    var resources: any ResourceRepository
    var members: any MemberRepository
    /// Factory, not instance: the radar needs fresh viewer context per open.
    var proximity: @Sendable (_ viewerId: String, _ connectedIds: Set<String>) -> any ProximityProvider

    static func mock(backend: MockBackend = .shared) -> Repos {
        Repos(
            feed: MockFeedRepository(backend: backend),
            events: MockEventRepository(backend: backend),
            resources: MockResourceRepository(backend: backend),
            members: MockMemberRepository(backend: backend),
            proximity: { viewerId, connectedIds in
                MockProximityProvider(backend: backend, viewerId: viewerId, connectedIds: connectedIds)
            }
        )
    }
}

private struct ReposKey: EnvironmentKey {
    static let defaultValue = Repos.mock()
}

extension EnvironmentValues {
    var repos: Repos {
        get { self[ReposKey.self] }
        set { self[ReposKey.self] = newValue }
    }
}
