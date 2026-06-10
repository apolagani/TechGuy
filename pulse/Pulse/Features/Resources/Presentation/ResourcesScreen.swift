import SwiftUI
import SwiftData
import SafariServices
import Observation

@MainActor
@Observable
final class ResourcesViewModel {
    private(set) var resources: [FBLAResource] = []
    private(set) var bookmarks: Set<String> = []
    private(set) var offline: Set<String> = []
    private(set) var isLoading = true
    var category: ResourceCategory = .competitiveEvents
    var query = ""

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    func load() async {
        resources = (try? await app.repos.resources.resources()) ?? []
        refreshLocal()
        isLoading = false
    }

    func refreshLocal() {
        let rows = (try? app.context.fetch(FetchDescriptor<PersistedBookmark>())) ?? []
        bookmarks = Set(rows.map(\.resourceId))
        offline = Set(rows.filter(\.savedOffline).map(\.resourceId))
    }

    /// Searching cuts across every category; browsing is per-tab.
    var visible: [FBLAResource] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            return FuzzySearch.search(trimmed, in: resources)
        }
        return resources.filter { $0.category == category }
    }

    /// "Frequently used": top 5 by tap count, behavior-learned (PRD §5.3).
    var frequents: [FBLAResource] {
        let stats = (try? app.context.fetch(FetchDescriptor<PersistedResourceStat>())) ?? []
        let ranked = stats.sorted {
            $0.taps != $1.taps ? $0.taps > $1.taps : $0.lastTapped > $1.lastTapped
        }
        let byId = Dictionary(uniqueKeysWithValues: resources.map { ($0.id, $0) })
        return ranked.prefix(5).compactMap { byId[$0.resourceId] }
    }

    func recordTap(_ resource: FBLAResource) {
        let id = resource.id
        let descriptor = FetchDescriptor<PersistedResourceStat>(predicate: #Predicate { $0.resourceId == id })
        if let existing = try? app.context.fetch(descriptor).first {
            existing.taps += 1
            existing.lastTapped = .now
        } else {
            app.context.insert(PersistedResourceStat(resourceId: id))
        }
        try? app.context.save()
    }

    func toggleBookmark(_ resource: FBLAResource) {
        let id = resource.id
        let descriptor = FetchDescriptor<PersistedBookmark>(predicate: #Predicate { $0.resourceId == id })
        if let existing = try? app.context.fetch(descriptor).first {
            app.context.delete(existing)
        } else {
            app.context.insert(PersistedBookmark(resourceId: id))
            Haptics.success()
        }
        try? app.context.save()
        refreshLocal()
    }

    /// Demo scope: flips the persisted flag and badges the row — a real build
    /// would download the document into the app sandbox here.
    func toggleOffline(_ resource: FBLAResource) {
        let id = resource.id
        let descriptor = FetchDescriptor<PersistedBookmark>(predicate: #Predicate { $0.resourceId == id })
        let row: PersistedBookmark
        if let existing = try? app.context.fetch(descriptor).first {
            row = existing
        } else {
            row = PersistedBookmark(resourceId: id)
            app.context.insert(row)
        }
        row.savedOffline.toggle()
        try? app.context.save()
        refreshLocal()
        app.toasts.show(row.savedOffline ? "Saved for offline" : "Removed offline copy", style: .success)
    }
}

struct ResourcesScreen: View {
    @Environment(AppModel.self) private var app
    @State private var vm: ResourcesViewModel?
    @State private var presentedURL: IdentifiableURL?

    var body: some View {
        ScreenScaffold(title: "Resources", subtitle: "The FBLA library, searchable") {
            if let vm {
                content(vm)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if vm == nil { vm = ResourcesViewModel(app: app) }
        }
        .task { await vm?.load() }
        .sheet(item: $presentedURL) { wrapped in
            SafariView(url: wrapped.url)
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func content(_ vm: ResourcesViewModel) -> some View {
        VStack(spacing: DS.Spacing.sm) {
            searchField(vm)
            if vm.query.trimmingCharacters(in: .whitespaces).isEmpty {
                FilterChipsBar(
                    options: ResourceCategory.allCases,
                    label: \.label,
                    selection: Binding(get: { vm.category }, set: { vm.category = $0 })
                )
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    if vm.isLoading {
                        ForEach(0..<5, id: \.self) { _ in SkeletonCard() }
                    } else {
                        if vm.query.isEmpty && !vm.frequents.isEmpty {
                            Text("FREQUENTLY USED")
                                .font(DS.Typo.micro)
                                .foregroundStyle(DS.Palette.fblaGold)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(vm.frequents) { resource in
                                row(vm, resource: resource)
                            }
                            Divider().overlay(DS.Palette.glassEdge).padding(.vertical, DS.Spacing.xs)
                        }
                        if vm.visible.isEmpty {
                            EmptyStateView(
                                symbol: "magnifyingglass",
                                message: "No matches for “\(vm.query)” — try fewer words."
                            )
                        } else {
                            ForEach(vm.visible) { resource in
                                row(vm, resource: resource)
                            }
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.md)
                .tabBarClearance()
            }
            .scrollIndicators(.hidden)
        }
    }

    private func searchField(_ vm: ResourcesViewModel) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DS.Palette.textTertiary)
            TextField(
                "Search guides, templates, FAQs…",
                text: Binding(get: { vm.query }, set: { vm.query = $0 })
            )
            .font(DS.Typo.body)
            .foregroundStyle(DS.Palette.textPrimary)
            .autocorrectionDisabled()
            .accessibilityLabel("Search resources")
            if !vm.query.isEmpty {
                Button {
                    vm.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DS.Palette.textTertiary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, 11)
        .glassChrome(cornerRadius: DS.Radius.full)
        .padding(.horizontal, DS.Spacing.md)
    }

    private func row(_ vm: ResourcesViewModel, resource: FBLAResource) -> some View {
        Button {
            Haptics.tap()
            vm.recordTap(resource)
            presentedURL = IdentifiableURL(url: resource.url)
        } label: {
            ResourceRow(
                resource: resource,
                isBookmarked: vm.bookmarks.contains(resource.id),
                isSavedOffline: vm.offline.contains(resource.id),
                onBookmark: { vm.toggleBookmark(resource) }
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                vm.toggleOffline(resource)
            } label: {
                Label(
                    vm.offline.contains(resource.id) ? "Remove offline copy" : "Save for offline",
                    systemImage: vm.offline.contains(resource.id) ? "trash" : "arrow.down.circle"
                )
            }
            ShareLink(item: resource.url) {
                Label("Share link", systemImage: "square.and.arrow.up")
            }
        }
    }
}

struct IdentifiableURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// In-app browser so members never lose their place in the library.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(DS.Palette.fblaBlueLight)
        controller.preferredBarTintColor = UIColor(DS.Palette.deepNight)
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
