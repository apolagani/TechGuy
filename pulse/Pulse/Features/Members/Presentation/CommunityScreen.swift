import SwiftUI
import SwiftData
import Observation

@MainActor
@Observable
final class CommunityViewModel {
    private(set) var members: [Member] = []
    private(set) var chaptersById: [String: Chapter] = [:]
    private(set) var connectionStates: [String: ConnectionDisplayState] = [:]
    private(set) var igPosts: [Announcement] = []
    private(set) var xPosts: [Announcement] = []
    private(set) var isLoading = true
    var query = ""
    var stateFilter = "All"

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    func load() async {
        let all = (try? await app.repos.members.members()) ?? []
        members = all.filter { $0.id != World.nationalAccountId && $0.id != app.currentUser?.id }
        let chapters = (try? await app.repos.members.chapters()) ?? []
        chaptersById = Dictionary(uniqueKeysWithValues: chapters.map { ($0.id, $0) })
        igPosts = (try? await app.repos.feed.externalPosts(platform: .instagram)) ?? []
        xPosts = (try? await app.repos.feed.externalPosts(platform: .x)) ?? []
        refreshConnections()
        isLoading = false
    }

    func refreshConnections() {
        let rows = (try? app.context.fetch(FetchDescriptor<PersistedConnection>())) ?? []
        connectionStates = Dictionary(uniqueKeysWithValues: rows.compactMap { row in
            row.memberId.map { ($0, row.statusRaw == "connected" ? ConnectionDisplayState.connected : .requested) }
        })
    }

    var stateOptions: [String] {
        ["All"] + Set(members.map(\.state)).sorted()
    }

    var visible: [Member] {
        var result = members
        if stateFilter != "All" {
            result = result.filter { $0.state == stateFilter }
        }
        let trimmed = query.trimmingCharacters(in: .whitespaces).lowercased()
        if !trimmed.isEmpty {
            result = result.filter { member in
                member.name.lowercased().contains(trimmed)
                    || member.skills.contains { $0.lowercased().contains(trimmed) }
            }
        }
        return result.sorted { $0.name < $1.name }
    }

    func requestConnection(_ member: Member) {
        guard connectionStates[member.id] == nil else { return }
        app.context.insert(PersistedConnection(
            memberId: member.id,
            displayName: member.name,
            detail: chaptersById[member.chapterId]?.name,
            kindRaw: "member",
            statusRaw: "requested"
        ))
        try? app.context.save()
        refreshConnections()
        Haptics.success()
        app.toasts.show("Connection request sent to \(member.name)", style: .success)
        app.evaluateCountBadges()
    }

    var myChapterHandles: [SocialPlatform: String] {
        app.myChapter?.socialHandles ?? [:]
    }
}

/// String wrapper so FilterChipsBar (Identifiable-constrained) can take
/// plain state codes.
struct StateOption: Hashable, Identifiable {
    var value: String
    var id: String { value }
}

struct CommunityScreen: View {
    @Environment(AppModel.self) private var app
    @State private var vm: CommunityViewModel?
    @State private var showRadar = false
    @State private var showMentor = false
    @State private var showScanner = false
    @State private var showCoach = false

    var body: some View {
        ScreenScaffold(title: "Community", subtitle: "250,000 future business leaders") {
            if let vm {
                content(vm)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if vm == nil { vm = CommunityViewModel(app: app) }
            vm?.refreshConnections()
        }
        .task { await vm?.load() }
        .fullScreenCover(isPresented: $showRadar) { RadarScreen() }
        .sheet(isPresented: $showMentor) { MentorScreen() }
        .sheet(isPresented: $showScanner) { ScannerScreen() }
        .sheet(isPresented: $showCoach) { CoachScreen() }
    }

    @ViewBuilder
    private func content(_ vm: CommunityViewModel) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.Spacing.sm) {
                featureCards

                if vm.isLoading {
                    SkeletonCard()
                    SkeletonCard()
                } else {
                    socialSection(vm)

                    Text("DIRECTORY")
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.fblaGold)
                        .padding(.top, DS.Spacing.xs)
                        .accessibilityAddTraits(.isHeader)

                    searchField(vm)
                    FilterChipsBar(
                        options: vm.stateOptions.map(StateOption.init(value:)),
                        label: \.value,
                        selection: Binding(
                            get: { StateOption(value: vm.stateFilter) },
                            set: { vm.stateFilter = $0.value }
                        )
                    )
                    .padding(.horizontal, -DS.Spacing.md)

                    if vm.visible.isEmpty {
                        EmptyStateView(symbol: "person.crop.circle.badge.questionmark",
                                       message: "Nobody matches that search yet.")
                    } else {
                        GlassCard(variant: .flat) {
                            LazyVStack(spacing: 2) {
                                ForEach(vm.visible.prefix(60)) { member in
                                    NavigationLink(value: member) {
                                        MemberRow(
                                            member: member,
                                            chapterName: vm.chaptersById[member.chapterId]?.name,
                                            connection: vm.connectionStates[member.id] ?? .none,
                                            onConnect: { vm.requestConnection(member) }
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.Spacing.md)
            .tabBarClearance()
        }
        .scrollIndicators(.hidden)
    }

    private var featureCards: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.Spacing.xs), GridItem(.flexible())],
                  spacing: DS.Spacing.xs) {
            featureCard(symbol: "dot.radiowaves.left.and.right", title: "Radar",
                        caption: "Who's nearby") { showRadar = true }
            featureCard(symbol: "person.2.fill", title: "Mentor",
                        caption: "Get matched") { showMentor = true }
            featureCard(symbol: "camera.viewfinder", title: "Scan",
                        caption: "Card → contact") { showScanner = true }
            featureCard(symbol: "waveform.and.mic", title: "Coach",
                        caption: "Scored rehearsals") { showCoach = true }
        }
    }

    private func featureCard(symbol: String, title: String, caption: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(DS.Palette.accentCyan)
                Text(title)
                    .font(DS.Typo.subBody.weight(.bold))
                    .foregroundStyle(DS.Palette.textPrimary)
                Text(caption)
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Spacing.sm)
            .glassChrome(cornerRadius: DS.Radius.md)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title): \(caption)")
    }

    @ViewBuilder
    private func socialSection(_ vm: CommunityViewModel) -> some View {
        Text("CHAPTER SOCIAL")
            .font(DS.Typo.micro)
            .foregroundStyle(DS.Palette.fblaGold)
            .accessibilityAddTraits(.isHeader)
        SocialLinkRow(handles: vm.myChapterHandles)
        if let igHandle = vm.myChapterHandles[.instagram] {
            InstagramGridMock(handle: igHandle, posts: vm.igPosts)
        }
        XFeedCards(handle: "FBLA_National", posts: Array(vm.xPosts.prefix(3)))
    }

    private func searchField(_ vm: CommunityViewModel) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DS.Palette.textTertiary)
            TextField(
                "Search by name or skill…",
                text: Binding(get: { vm.query }, set: { vm.query = $0 })
            )
            .font(DS.Typo.body)
            .foregroundStyle(DS.Palette.textPrimary)
            .autocorrectionDisabled()
            .accessibilityLabel("Search members")
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, 11)
        .glassChrome(cornerRadius: DS.Radius.full)
    }
}

struct MemberDetailScreen: View {
    let member: Member
    @Environment(AppModel.self) private var app
    @State private var chapter: Chapter?
    @State private var connectionState: ConnectionDisplayState = .none

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    header
                    if !member.bio.isEmpty {
                        GlassCard(variant: .flat) {
                            Text(member.bio)
                                .font(DS.Typo.body)
                                .foregroundStyle(DS.Palette.textPrimary)
                        }
                    }
                    if member.privacy.showSkills && !member.skills.isEmpty {
                        skillsCard
                    }
                    if member.privacy.showHistory && !member.competitiveHistory.isEmpty {
                        historyCard
                    }
                    if !sharedEvents.isEmpty {
                        GlassCard(variant: .flat) {
                            Label("You both competed in \(sharedEvents.joined(separator: ", "))",
                                  systemImage: "sparkles")
                                .font(DS.Typo.caption)
                                .foregroundStyle(DS.Palette.accentCyan)
                        }
                    }
                    connectButton
                }
                .padding(.horizontal, DS.Spacing.md)
                .tabBarClearance()
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            chapter = try? await app.repos.members.chapter(id: member.chapterId)
            refreshState()
        }
    }

    private var header: some View {
        GlassCard(variant: .elevated, tilt: true) {
            HStack(spacing: DS.Spacing.md) {
                AvatarView(name: member.name, seed: member.avatarSeed, size: 72, showRing: member.role == .officer)
                VStack(alignment: .leading, spacing: 4) {
                    Text(member.name)
                        .font(DS.Typo.title)
                        .foregroundStyle(DS.Palette.textPrimary)
                    if let pronouns = member.pronouns {
                        Text(pronouns)
                            .font(DS.Typo.caption)
                            .foregroundStyle(DS.Palette.textTertiary)
                    }
                    Text([chapter?.name, member.privacy.showGrade ? member.grade.label : nil, member.state]
                        .compactMap(\.self).joined(separator: " · "))
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                    HStack(spacing: 6) {
                        if member.role == .officer {
                            Chip(text: "Officer", symbol: "checkmark.seal.fill", tint: DS.Palette.fblaGold)
                        }
                        if member.mentorInterest == .mentor || member.mentorInterest == .both {
                            Chip(text: "Mentors", symbol: "person.2.fill", tint: DS.Palette.accentCyan)
                        }
                    }
                }
                Spacer()
            }
        }
    }

    private var skillsCard: some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("SKILLS")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
                FlowChips(items: member.skills)
            }
        }
    }

    private var historyCard: some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("COMPETITIVE HISTORY")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textSecondary)
                ForEach(member.competitiveHistory, id: \.self) { record in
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

    private var sharedEvents: [String] {
        guard let mine = app.currentUser else { return [] }
        let mySet = Set(mine.competitiveHistory.map(\.eventName))
        let theirs = Set(member.competitiveHistory.map(\.eventName))
        return mySet.intersection(theirs).sorted()
    }

    @ViewBuilder
    private var connectButton: some View {
        switch connectionState {
        case .none:
            Button {
                connect()
            } label: {
                Label("Request connection", systemImage: "person.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
        case .requested:
            Label("Request sent", systemImage: "hourglass")
                .font(DS.Typo.body.weight(.semibold))
                .foregroundStyle(DS.Palette.fblaGold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .glassChrome(cornerRadius: DS.Radius.full)
        case .connected:
            Label("Connected", systemImage: "checkmark.circle.fill")
                .font(DS.Typo.body.weight(.semibold))
                .foregroundStyle(DS.Palette.success)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .glassChrome(cornerRadius: DS.Radius.full)
        }
    }

    private func refreshState() {
        let id = member.id
        let descriptor = FetchDescriptor<PersistedConnection>(predicate: #Predicate { $0.memberId == id })
        if let row = try? app.context.fetch(descriptor).first {
            connectionState = row.statusRaw == "connected" ? .connected : .requested
        } else {
            connectionState = .none
        }
    }

    private func connect() {
        app.context.insert(PersistedConnection(
            memberId: member.id,
            displayName: member.name,
            detail: chapter?.name,
            kindRaw: "member",
            statusRaw: "requested"
        ))
        try? app.context.save()
        refreshState()
        Haptics.success()
        app.toasts.show("Connection request sent to \(member.name)", style: .success)
        app.evaluateCountBadges()
    }
}

/// Wrapping chip layout for skill tags.
struct FlowChips: View {
    var items: [String]

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Chip(text: item, tint: DS.Palette.fblaBlueLight)
            }
        }
    }
}

/// Minimal flow layout (Layout protocol) — wraps chips onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width.isFinite ? width : x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
