import SwiftUI
import SwiftData
import Observation

enum EventScopeFilter: String, CaseIterable, Identifiable {
    case all, mine, chapter, state, national

    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "All"
        case .mine: return "My Events"
        case .chapter: return "Chapter"
        case .state: return "State"
        case .national: return "National"
        }
    }
}

enum CalendarMode: String, CaseIterable, Identifiable {
    case month, agenda

    var id: String { rawValue }
    var symbol: String { self == .month ? "square.grid.3x3" : "list.bullet.below.rectangle" }
    var label: String { self == .month ? "Month grid" : "Agenda list" }
}

@MainActor
@Observable
final class EventsViewModel {
    private(set) var events: [Event] = []
    private(set) var rsvpByEvent: [String: RSVPStatus] = [:]
    private(set) var isLoading = true
    var mode: CalendarMode = .month
    var filter: EventScopeFilter = .all
    var displayedMonth = Date()
    var selectedDay: Date? = Calendar.current.startOfDay(for: .now)

    private unowned let app: AppModel

    init(app: AppModel) {
        self.app = app
    }

    func load() async {
        events = (try? await app.repos.events.events()) ?? []
        refreshRSVPs()
        isLoading = false
    }

    func refreshRSVPs() {
        let rows = (try? app.context.fetch(FetchDescriptor<PersistedRSVP>())) ?? []
        rsvpByEvent = Dictionary(uniqueKeysWithValues: rows.compactMap { row in
            row.status.map { (row.eventId, $0) }
        })
    }

    var filteredEvents: [Event] {
        switch filter {
        case .all:
            return events
        case .mine:
            return events.filter { rsvpByEvent[$0.id] != nil }
        case .chapter:
            return events.filter { $0.scope == .chapter && $0.chapterId == app.currentUser?.chapterId }
        case .state:
            return events.filter { $0.scope == .state }
        case .national:
            return events.filter { $0.scope == .national }
        }
    }

    var eventsByDay: [Date: [Event]] {
        EventLogic.eventsByDay(filteredEvents)
    }

    var selectedDayEvents: [Event] {
        guard let selectedDay else { return [] }
        return (eventsByDay[selectedDay] ?? []).sorted { $0.start < $1.start }
    }

    var agendaSections: [(day: Date, events: [Event])] {
        let upcoming = EventLogic.upcoming(filteredEvents)
        let grouped = EventLogic.eventsByDay(upcoming)
        return grouped.keys.sorted().map { ($0, grouped[$0]!.sorted { $0.start < $1.start }) }
    }

    var nextUp: Event? {
        EventLogic.nextUp(events: events, rsvpdIds: goingIds)
    }

    var goingIds: Set<String> {
        Set(rsvpByEvent.filter { $0.value == .going }.map(\.key))
    }

    /// Overlapping pairs among events the member committed to (PRD §5.2
    /// conflict detection).
    var conflictedIds: Set<String> {
        let going = events.filter { goingIds.contains($0.id) }
        let pairs = EventLogic.conflicts(in: going)
        return Set(pairs.flatMap { [$0.0.id, $0.1.id] })
    }
}

struct EventsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var vm: EventsViewModel?

    var body: some View {
        ScreenScaffold(title: "Events", subtitle: "Calendar & reminders") {
            if let vm {
                content(vm)
            } else {
                Color.clear
            }
        } trailing: {
            if let vm {
                modeToggle(vm)
            }
        }
        .onAppear {
            if vm == nil { vm = EventsViewModel(app: app) }
        }
        .task { await vm?.load() }
        .onChange(of: app.presentedCelebration?.id) {
            vm?.refreshRSVPs()   // detail screen RSVPs land while we're hidden
        }
    }

    private func modeToggle(_ vm: EventsViewModel) -> some View {
        HStack(spacing: 4) {
            ForEach(CalendarMode.allCases) { mode in
                Button {
                    Haptics.selection()
                    withAnimation(DS.Spring.standard) { vm.mode = mode }
                } label: {
                    Image(systemName: mode.symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(vm.mode == mode ? .white : DS.Palette.textSecondary)
                        .frame(width: 36, height: 32)
                        .background {
                            if vm.mode == mode {
                                RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                    .fill(DS.brandGradient)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mode.label)
                .accessibilityAddTraits(vm.mode == mode ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(DS.Palette.glassWhite, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
    }

    @ViewBuilder
    private func content(_ vm: EventsViewModel) -> some View {
        ScrollView {
            VStack(spacing: DS.Spacing.sm) {
                if vm.isLoading {
                    SkeletonCard()
                    SkeletonCard()
                } else {
                    if let next = vm.nextUp {
                        NavigationLink(value: next) {
                            NextUpHero(event: next, rsvpStatus: vm.rsvpByEvent[next.id])
                        }
                        .buttonStyle(.plain)
                    }

                    if !vm.conflictedIds.isEmpty {
                        conflictBanner(count: vm.conflictedIds.count)
                    }

                    FilterChipsBar(
                        options: EventScopeFilter.allCases,
                        label: \.label,
                        selection: Binding(get: { vm.filter }, set: { vm.filter = $0 })
                    )
                    .padding(.horizontal, -DS.Spacing.md)

                    switch vm.mode {
                    case .month:
                        GlassCard {
                            CalendarMonthGrid(
                                displayedMonth: Binding(get: { vm.displayedMonth }, set: { vm.displayedMonth = $0 }),
                                selectedDay: Binding(get: { vm.selectedDay }, set: { vm.selectedDay = $0 }),
                                eventsByDay: vm.eventsByDay
                            )
                        }
                        dayList(vm)
                    case .agenda:
                        agendaList(vm)
                    }
                }
            }
            .padding(.horizontal, DS.Spacing.md)
            .tabBarClearance()
        }
        .scrollIndicators(.hidden)
        .refreshable {
            await vm.load()
        }
    }

    private func conflictBanner(count: Int) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(DS.Palette.warning)
            Text("\(count) of your RSVPs overlap — check the marked events.")
                .font(DS.Typo.caption)
                .foregroundStyle(DS.Palette.textPrimary)
            Spacer()
        }
        .padding(DS.Spacing.sm)
        .background(DS.Palette.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .strokeBorder(DS.Palette.warning.opacity(0.4), lineWidth: 1)
        )
        .accessibilityLabel("Warning: \(count) of your RSVPs have time conflicts")
    }

    @ViewBuilder
    private func dayList(_ vm: EventsViewModel) -> some View {
        if let day = vm.selectedDay {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(Fmt.full.string(from: day).components(separatedBy: " at ").first ?? "")
                    .font(DS.Typo.caption)
                    .foregroundStyle(DS.Palette.textSecondary)
                    .padding(.top, DS.Spacing.xs)
                if vm.selectedDayEvents.isEmpty {
                    EmptyStateView(
                        symbol: "calendar.badge.plus",
                        message: "Your day looks open. Find something worth showing up for."
                    )
                } else {
                    ForEach(vm.selectedDayEvents) { event in
                        NavigationLink(value: event) {
                            EventCard(
                                event: event,
                                rsvpStatus: vm.rsvpByEvent[event.id],
                                hasConflict: vm.conflictedIds.contains(event.id)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func agendaList(_ vm: EventsViewModel) -> some View {
        LazyVStack(alignment: .leading, spacing: DS.Spacing.xs, pinnedViews: []) {
            ForEach(vm.agendaSections, id: \.day) { section in
                Text(agendaHeader(section.day))
                    .font(DS.Typo.caption.weight(.bold))
                    .foregroundStyle(DS.Palette.accentCyan)
                    .padding(.top, DS.Spacing.sm)
                    .accessibilityAddTraits(.isHeader)
                ForEach(section.events) { event in
                    NavigationLink(value: event) {
                        EventCard(
                            event: event,
                            rsvpStatus: vm.rsvpByEvent[event.id],
                            hasConflict: vm.conflictedIds.contains(event.id)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func agendaHeader(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInTomorrow(day) { return "Tomorrow" }
        return "\(Fmt.weekdayShort.string(from: day)) · \(Fmt.monthDay.string(from: day))"
    }
}
