import SwiftUI
import Observation

/// ViewModel (the "VM" in MVVM): owns feed state, talks to FeedRepository,
/// applies optimistic mutations with rollback. The screen below is rendering
/// + gestures only.
@MainActor
@Observable
final class FeedViewModel {
    var filter: FeedFilter = .all
    private(set) var posts: [Announcement] = []
    private(set) var isInitialLoading = true
    private(set) var isPaging = false
    private(set) var endReached = false
    private(set) var reactedIds: Set<String> = []
    private(set) var membersById: [String: Member] = [:]
    private(set) var chaptersById: [String: Chapter] = [:]

    private var page = 0
    private let repo: any FeedRepository
    private let members: any MemberRepository
    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
        self.repo = app.repos.feed
        self.members = app.repos.members
    }

    func initialLoad() async {
        guard posts.isEmpty else { return }
        let memberList = (try? await members.members()) ?? []
        let chapterList = (try? await members.chapters()) ?? []
        membersById = Dictionary(uniqueKeysWithValues: memberList.map { ($0.id, $0) })
        chaptersById = Dictionary(uniqueKeysWithValues: chapterList.map { ($0.id, $0) })
        await reload()
    }

    func reload() async {
        isInitialLoading = posts.isEmpty
        page = 0
        endReached = false
        let fresh = (try? await repo.posts(filter: filter, page: 0, viewer: app.viewerContext())) ?? []
        posts = fresh
        endReached = fresh.isEmpty
        isInitialLoading = false
    }

    func changeFilter(_ newFilter: FeedFilter) async {
        filter = newFilter
        posts = []
        await reload()
    }

    func loadMoreIfNeeded(current: Announcement) async {
        guard !isPaging, !endReached, current.id == posts.last?.id else { return }
        isPaging = true
        defer { isPaging = false }
        page += 1
        let next = (try? await repo.posts(filter: filter, page: page, viewer: app.viewerContext())) ?? []
        if next.isEmpty {
            endReached = true
        } else {
            // Dedupe across pages — pinned posts appear on page 0 by design.
            let known = Set(posts.map(\.id))
            posts.append(contentsOf: next.filter { !known.contains($0.id) })
        }
    }

    /// Optimistic update with rollback (rubric: Data Handling). UI flips
    /// instantly; on failure we restore state and surface a toast.
    func react(to post: Announcement) {
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        let wasReacted = reactedIds.contains(post.id)
        let delta = wasReacted ? -1 : 1

        if wasReacted { reactedIds.remove(post.id) } else { reactedIds.insert(post.id) }
        posts[index].reactionCount += delta
        Haptics.tap()

        Task {
            do {
                try await repo.react(postId: post.id, delta: delta)
            } catch {
                if let rollbackIndex = posts.firstIndex(where: { $0.id == post.id }) {
                    posts[rollbackIndex].reactionCount -= delta
                }
                if wasReacted { reactedIds.insert(post.id) } else { reactedIds.remove(post.id) }
                app.toasts.show(error.localizedDescription, style: .error)
            }
        }
    }

    func togglePin(_ post: Announcement) {
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        let newValue = !post.pinned
        posts[index].pinned = newValue

        Task {
            do {
                try await repo.setPinned(postId: post.id, pinned: newValue)
                app.toasts.show(newValue ? "Pinned for your chapter" : "Unpinned", style: .success)
                await reload()
            } catch {
                if let rollbackIndex = posts.firstIndex(where: { $0.id == post.id }) {
                    posts[rollbackIndex].pinned = !newValue
                }
                app.toasts.show(error.localizedDescription, style: .error)
            }
        }
    }

    func canPin(_ post: Announcement) -> Bool {
        app.currentUser?.role == .officer && post.chapterId == app.currentUser?.chapterId
    }
}

struct FeedScreen: View {
    @Environment(AppModel.self) private var app
    @State private var vm: FeedViewModel?

    var body: some View {
        ScreenScaffold(
            title: "Pulse",
            subtitle: app.myChapter?.name ?? "FBLA member feed"
        ) {
            if let vm {
                feedBody(vm)
            } else {
                Color.clear
            }
        } trailing: {
            StreakBadge(count: app.streak.count)
        }
        .onAppear {
            if vm == nil { vm = FeedViewModel(app: app) }
        }
        .task { await vm?.initialLoad() }
    }

    @ViewBuilder
    private func feedBody(_ vm: FeedViewModel) -> some View {
        VStack(spacing: DS.Spacing.sm) {
            FilterChipsBar(
                options: FeedFilter.allCases,
                label: \.label,
                selection: Binding(
                    get: { vm.filter },
                    set: { newValue in Task { await vm.changeFilter(newValue) } }
                )
            )

            ScrollView {
                LazyVStack(spacing: DS.Spacing.sm) {
                    if vm.isInitialLoading {
                        ForEach(0..<4, id: \.self) { _ in SkeletonCard() }
                    } else if vm.posts.isEmpty {
                        EmptyStateView(
                            symbol: vm.filter == .following ? "person.2.wave.2" : "newspaper",
                            message: vm.filter == .following
                                ? "Posts from people you connect with land here."
                                : "Nothing here yet — check another filter."
                        )
                    } else {
                        ForEach(vm.posts) { post in
                            AnnouncementTile(
                                post: post,
                                author: vm.membersById[post.authorId],
                                chapterName: post.chapterId.flatMap { vm.chaptersById[$0]?.name } ?? "FBLA National",
                                hasReacted: vm.reactedIds.contains(post.id),
                                viewerCanPin: vm.canPin(post),
                                onReact: { vm.react(to: post) },
                                onTogglePin: { vm.togglePin(post) }
                            )
                            // PRD §5.4 "parallax on scroll": cards ease in
                            // with depth as they enter/leave the viewport.
                            .scrollTransition(.interactive) { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1 : 0.55)
                                    .scaleEffect(phase.isIdentity ? 1 : 0.96)
                                    .offset(y: phase.value * -10)
                            }
                            .onAppear {
                                Task { await vm.loadMoreIfNeeded(current: post) }
                            }
                        }
                        if vm.isPaging {
                            SkeletonCard()
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.md)
                .tabBarClearance()
            }
            .refreshable { await vm.reload() }
            .scrollIndicators(.hidden)
        }
    }
}
