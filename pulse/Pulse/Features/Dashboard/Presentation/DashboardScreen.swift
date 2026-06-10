import SwiftUI
import Charts
import Observation

@MainActor
@Observable
final class DashboardViewModel {
    private(set) var metrics: ChapterMetrics?
    private(set) var chapter: Chapter?
    private(set) var isLoading = true

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    func load() async {
        guard let chapterId = app.currentUser?.chapterId else { return }
        let chapter = try? await app.repos.members.chapter(id: chapterId)
        let members = (try? await app.repos.members.members()) ?? []
        let events = (try? await app.repos.events.events()) ?? []
        let posts = (try? await app.repos.feed.posts(filter: .myChapter, page: 0, viewer: app.viewerContext())) ?? []

        self.chapter = chapter
        if let chapter {
            metrics = ChapterMetricsBuilder.build(
                chapter: chapter,
                members: members,
                events: events,
                announcements: posts
            )
        }
        isLoading = false
    }
}

/// Chapter Pulse (PRD §6.5): one glance tells an officer whether the chapter
/// is healthy or quiet. All charts are first-party Swift Charts.
struct DashboardScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var vm: DashboardViewModel?

    var body: some View {
        NavigationStack {
            ZStack {
                DS.backgroundGradient.ignoresSafeArea()
                if app.currentUser?.role != .officer {
                    EmptyStateView(symbol: "lock.fill",
                                   message: "Chapter Pulse is officer-only. Ask your president for a walkthrough.")
                } else if let vm {
                    content(vm)
                }
            }
            .navigationTitle("Chapter Pulse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear {
            if vm == nil { vm = DashboardViewModel(app: app) }
        }
        .task { await vm?.load() }
    }

    @ViewBuilder
    private func content(_ vm: DashboardViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if vm.isLoading {
                    SkeletonCard()
                    SkeletonCard()
                } else if let metrics = vm.metrics {
                    healthHeader(vm, metrics: metrics)
                    HStack(spacing: DS.Spacing.xs) {
                        StatTile(value: "\(metrics.totalMembers)", label: "Members", tint: DS.Palette.fblaBlueLight)
                        StatTile(value: "\(metrics.activeThisWeek)", label: "Active this week", tint: DS.Palette.success)
                        StatTile(value: "\(Int(metrics.rsvpRate * 100))%", label: "RSVP rate", tint: DS.Palette.fblaGold)
                        StatTile(value: "\(metrics.socialReach)", label: "Social reach", tint: DS.Palette.accentMagenta)
                    }
                    weeklyCard(metrics)
                    trendCard(metrics)
                    mixCard(metrics)
                }
            }
            .padding(DS.Spacing.md)
        }
        .scrollIndicators(.hidden)
    }

    private func healthHeader(_ vm: DashboardViewModel, metrics: ChapterMetrics) -> some View {
        GlassCard(variant: .elevated, tilt: true) {
            HStack(spacing: DS.Spacing.lg) {
                ZStack {
                    Circle().stroke(DS.Palette.glassWhite, lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: CGFloat(metrics.healthScore) / 100)
                        .stroke(
                            AngularGradient(colors: [DS.Palette.accentCyan, DS.Palette.success], center: .center),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(metrics.healthScore)")
                            .font(.system(size: 30, weight: .bold).monospacedDigit())
                            .foregroundStyle(DS.Palette.textPrimary)
                        Text("health")
                            .font(DS.Typo.micro)
                            .foregroundStyle(DS.Palette.textTertiary)
                    }
                }
                .frame(width: 110, height: 110)
                .accessibilityLabel("Chapter health score \(metrics.healthScore) out of 100")

                VStack(alignment: .leading, spacing: 4) {
                    Text(vm.chapter?.name ?? "")
                        .font(DS.Typo.title)
                        .foregroundStyle(DS.Palette.textPrimary)
                    Text(metrics.healthScore >= 60
                         ? "Healthy: members are showing up and engaging."
                         : "Quiet week — a pinned announcement usually wakes things up.")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                }
                Spacer()
            }
        }
    }

    private func weeklyCard(_ metrics: ChapterMetrics) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("ACTIVE MEMBERS · LAST 7 DAYS")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                Chart(metrics.weeklyActive) { day in
                    BarMark(
                        x: .value("Day", day.day, unit: .day),
                        y: .value("Active", day.count)
                    )
                    .foregroundStyle(DS.brandGradient)
                    .cornerRadius(4)
                }
                .frame(height: 140)
                .accessibilityLabel("Bar chart of daily active members, peak \(metrics.activeThisWeek)")
            }
        }
    }

    private func trendCard(_ metrics: ChapterMetrics) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("ENGAGEMENT TREND · 8 WEEKS")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                Chart(metrics.engagementTrend) { week in
                    AreaMark(
                        x: .value("Week", week.weekStart, unit: .weekOfYear),
                        y: .value("Engagement", week.value)
                    )
                    .foregroundStyle(
                        LinearGradient(colors: [DS.Palette.accentCyan.opacity(0.35), .clear],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    LineMark(
                        x: .value("Week", week.weekStart, unit: .weekOfYear),
                        y: .value("Engagement", week.value)
                    )
                    .foregroundStyle(DS.Palette.accentCyan)
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: 0...1)
                .frame(height: 140)
                .accessibilityLabel("Engagement trending \(metrics.engagementTrend.last.map { $0.value > 0.6 } == true ? "up" : "steady") over eight weeks")
            }
        }
    }

    private func mixCard(_ metrics: ChapterMetrics) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("EVENT MIX")
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.fblaGold)
                HStack(spacing: DS.Spacing.md) {
                    Chart(metrics.rsvpMix) { slice in
                        SectorMark(
                            angle: .value("Events", slice.count),
                            innerRadius: .ratio(0.62),
                            angularInset: 2
                        )
                        .foregroundStyle(DS.categoryColor(slice.category))
                        .cornerRadius(3)
                    }
                    .frame(width: 130, height: 130)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(metrics.rsvpMix) { slice in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(DS.categoryColor(slice.category))
                                    .frame(width: 8, height: 8)
                                Text("\(slice.category.label) · \(slice.count)")
                                    .font(DS.Typo.caption)
                                    .foregroundStyle(DS.Palette.textSecondary)
                            }
                        }
                    }
                    Spacer()
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Event mix: " + metrics.rsvpMix.map { "\($0.count) \($0.category.label)" }.joined(separator: ", "))
            }
        }
    }
}
