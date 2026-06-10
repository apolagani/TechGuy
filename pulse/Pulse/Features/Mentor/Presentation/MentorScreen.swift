import SwiftUI
import SwiftData
import Observation

@MainActor
@Observable
final class MentorViewModel {
    private(set) var matches: [MentorMatch] = []
    private(set) var menteeSuggestions: [MentorMatch] = []
    private(set) var requestedIds: Set<String> = []
    private(set) var isLoading = true

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    var myInterest: MentorInterest {
        app.currentUser?.mentorInterest ?? .none
    }

    func load() async {
        guard let me = app.currentUser else { return }
        let members = ((try? await app.repos.members.members()) ?? [])
            .filter { $0.id != World.nationalAccountId }

        if myInterest == .mentee || myInterest == .both || myInterest == .none {
            matches = MentorMatcher.matches(for: me, in: members)
        }
        if myInterest == .mentor || myInterest == .both {
            // Reverse direction: members who want a mentor, scored with me
            // as their mentor — but displayed as themselves.
            var suggestions: [MentorMatch] = []
            for candidate in members {
                guard candidate.id != me.id else { continue }
                guard candidate.mentorInterest == .mentee || candidate.mentorInterest == .both else { continue }
                guard candidate.grade.rawValue <= me.grade.rawValue else { continue }
                let scored = MentorMatcher.score(user: candidate, mentor: me)
                suggestions.append(MentorMatch(mentor: candidate, score: scored.score, reasons: scored.reasons))
            }
            suggestions.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.mentor.id < rhs.mentor.id
            }
            menteeSuggestions = Array(suggestions.prefix(3))
        }
        refreshRequested()
        isLoading = false
    }

    private func refreshRequested() {
        let rows = (try? app.context.fetch(FetchDescriptor<PersistedConnection>())) ?? []
        requestedIds = Set(rows.compactMap(\.memberId))
    }

    func intro(for match: MentorMatch) -> String {
        guard let me = app.currentUser else { return "" }
        return MentorMatcher.weeklyIntro(user: me, mentor: match.mentor, weekKey: Fmt.weekKey())
    }

    func copyIntro(for match: MentorMatch) {
        UIPasteboard.general.string = intro(for: match)
        Haptics.success()
        app.toasts.show("Intro copied — paste it anywhere", style: .success)
    }

    func request(_ match: MentorMatch) {
        guard !requestedIds.contains(match.mentor.id) else { return }
        app.context.insert(PersistedConnection(
            memberId: match.mentor.id,
            displayName: match.mentor.name,
            detail: "Mentor match",
            kindRaw: "member",
            statusRaw: "requested"
        ))
        try? app.context.save()
        refreshRequested()
        app.award(.mentorMatched)
        app.toasts.show("Mentorship request sent to \(match.mentor.name)", style: .success)
        app.evaluateCountBadges()
    }

    func optIn(_ interest: MentorInterest) {
        guard let profile = try? app.context.fetch(FetchDescriptor<PersistedProfile>()).first else { return }
        profile.mentorInterestRaw = interest.rawValue
        try? app.context.save()
        app.refreshUserFromStore()
        Task { await load() }
    }
}

struct MentorScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var vm: MentorViewModel?

    var body: some View {
        NavigationStack {
            ZStack {
                DS.backgroundGradient.ignoresSafeArea()
                if let vm {
                    content(vm)
                }
            }
            .navigationTitle("Mentor Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear {
            if vm == nil { vm = MentorViewModel(app: app) }
        }
        .task { await vm?.load() }
    }

    @ViewBuilder
    private func content(_ vm: MentorViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if vm.isLoading {
                    SkeletonCard()
                    SkeletonCard()
                } else if vm.myInterest == .none {
                    optInCard(vm)
                } else {
                    if !vm.matches.isEmpty {
                        Text("MENTORS FOR YOU")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.fblaGold)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(vm.matches) { match in
                            matchCard(vm, match: match)
                        }
                    }
                    if !vm.menteeSuggestions.isEmpty {
                        Text("MEMBERS YOU COULD MENTOR")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.accentCyan)
                            .padding(.top, DS.Spacing.xs)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(vm.menteeSuggestions) { match in
                            menteeCard(match)
                        }
                    }
                    if vm.matches.isEmpty && vm.menteeSuggestions.isEmpty {
                        EmptyStateView(symbol: "person.2",
                                       message: "No matches yet — add skills to your profile to sharpen the algorithm.")
                    }
                }
            }
            .padding(DS.Spacing.md)
        }
        .scrollIndicators(.hidden)
    }

    private func optInCard(_ vm: MentorViewModel) -> some View {
        GlassCard(variant: .elevated) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text("Mentorship is off")
                    .font(DS.Typo.title)
                    .foregroundStyle(DS.Palette.textPrimary)
                Text("Tell Pulse which side of the table you're on and the matcher does the rest — shared events, shared skills, same state.")
                    .font(DS.Typo.subBody)
                    .foregroundStyle(DS.Palette.textSecondary)
                HStack(spacing: DS.Spacing.xs) {
                    Button("I want a mentor") { vm.optIn(.mentee) }
                        .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                    Button("I can mentor") { vm.optIn(.mentor) }
                        .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
                }
            }
        }
    }

    private func matchCard(_ vm: MentorViewModel, match: MentorMatch) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                MemberRow(member: match.mentor, chapterName: nil)
                FlowLayout(spacing: 6) {
                    ForEach(match.reasons, id: \.self) { reason in
                        Chip(text: reason, symbol: "sparkles", tint: DS.Palette.accentCyan)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("THIS WEEK'S SUGGESTED INTRO")
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.textTertiary)
                    Text("“\(vm.intro(for: match))”")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                        .italic()
                }
                .padding(DS.Spacing.sm)
                .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))

                HStack(spacing: DS.Spacing.xs) {
                    Button {
                        vm.copyIntro(for: match)
                    } label: {
                        Label("Copy intro", systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))

                    if vm.requestedIds.contains(match.mentor.id) {
                        Label("Requested", systemImage: "hourglass")
                            .font(DS.Typo.subBody.weight(.semibold))
                            .foregroundStyle(DS.Palette.fblaGold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .glassChrome(cornerRadius: DS.Radius.full)
                    } else {
                        Button {
                            vm.request(match)
                        } label: {
                            Label("Request", systemImage: "person.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PulseButtonStyle(kind: .primary, fullWidth: true))
                    }
                }
            }
        }
    }

    private func menteeCard(_ match: MentorMatch) -> some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                MemberRow(member: match.mentor, chapterName: nil)
                if !match.reasons.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(match.reasons, id: \.self) { reason in
                            Chip(text: reason, tint: DS.Palette.accentMagenta)
                        }
                    }
                }
            }
        }
    }
}
