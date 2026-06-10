import SwiftUI
import SwiftData
import MapKit
import Observation

@MainActor
@Observable
final class EventDetailViewModel {
    let event: Event
    private(set) var status: RSVPStatus?
    var rule = ReminderRule()
    private(set) var conflicts: [Event] = []
    private(set) var remindersDenied = false

    private unowned let app: AppModel

    init(app: AppModel, event: Event) {
        self.app = app
        self.event = event
        if let row = fetchRow() {
            status = row.status
            rule = row.rule
        }
        Task { await computeConflicts() }
    }

    private func fetchRow() -> PersistedRSVP? {
        let id = event.id
        let descriptor = FetchDescriptor<PersistedRSVP>(predicate: #Predicate { $0.eventId == id })
        return try? app.context.fetch(descriptor).first
    }

    func setStatus(_ newStatus: RSVPStatus?) {
        // Semantic rule: no RSVPs to the past (PRD §8.2).
        if newStatus != nil, let error = Semantic.rsvpTiming(event: event) {
            app.toasts.show(error, style: .error)
            return
        }
        status = newStatus
        let row = fetchRow()
        switch (newStatus, row) {
        case (nil, let row?):
            app.context.delete(row)
        case (let some?, let row?):
            row.statusRaw = some.rawValue
            row.updatedAt = .now
        case (let some?, nil):
            app.context.insert(PersistedRSVP(eventId: event.id, statusRaw: some.rawValue, rule: rule))
        case (nil, nil):
            break
        }
        try? app.context.save()

        if newStatus == .going {
            Haptics.success()
            app.award(.firstRSVP)
            if event.category == .competition { app.award(.firstCompetition) }
            if event.category == .chapterMeeting { app.award(.chapterRegular) }
            Task { await syncReminders() }
        } else {
            Haptics.tap()
            Task { await ReminderScheduler.sync(event: event, rule: rule, enabled: false) }
        }
        Task { await computeConflicts() }
    }

    func updateRule(_ newRule: ReminderRule) {
        rule = newRule
        if let row = fetchRow() {
            row.rule = newRule
            try? app.context.save()
        }
        Task { await syncReminders() }
    }

    private func syncReminders() async {
        guard status == .going else { return }
        let authorized = await ReminderScheduler.requestAuthorization()
        remindersDenied = !authorized
        await ReminderScheduler.sync(event: event, rule: rule, enabled: authorized)
    }

    private func computeConflicts() async {
        let all = (try? await app.repos.events.events()) ?? []
        let rows = (try? app.context.fetch(FetchDescriptor<PersistedRSVP>())) ?? []
        let goingIds = Set(rows.filter { $0.status == .going }.map(\.eventId))
        guard goingIds.contains(event.id) else {
            conflicts = []
            return
        }
        conflicts = all.filter {
            $0.id != event.id && goingIds.contains($0.id) && EventLogic.overlaps($0, event)
        }
    }

    func addToCalendar() async {
        switch await CalendarBridge.add(event: event) {
        case .added:
            app.toasts.show("Added to your calendar", style: .success)
        case .denied:
            app.toasts.show("Calendar access denied — enable it in Settings.", style: .error)
        case .failed(let message):
            app.toasts.show(message, style: .error)
        }
    }
}

struct EventDetailScreen: View {
    let event: Event
    @Environment(AppModel.self) private var app
    @State private var vm: EventDetailViewModel?
    @State private var showCoach = false

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            if let vm {
                content(vm)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: "\(event.title) — \(Fmt.eventRange(event.start, event.end)). Tracked in Pulse, the FBLA member app.") {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share event")
            }
        }
        .onAppear {
            if vm == nil { vm = EventDetailViewModel(app: app, event: event) }
        }
        .sheet(isPresented: $showCoach) {
            CoachScreen(prefilledEventName: event.competitiveEventName)
        }
    }

    private func content(_ vm: EventDetailViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                header
                if !vm.conflicts.isEmpty {
                    conflictCard(vm.conflicts)
                }
                rsvpCard(vm)
                if vm.status == .going {
                    remindersCard(vm)
                }
                detailsCard
                if let lat = event.latitude, let lon = event.longitude {
                    mapCard(latitude: lat, longitude: lon)
                }
                if event.competitiveEventName != nil {
                    coachCard
                }
            }
            .padding(.horizontal, DS.Spacing.md)
            .tabBarClearance()
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack(spacing: 6) {
                Chip(text: event.category.label, symbol: event.category.symbol,
                     tint: DS.categoryColor(event.category))
                Chip(text: event.scope.label, tint: DS.Palette.textTertiary)
                Spacer()
                Text(Fmt.countdown(to: event.start))
                    .font(DS.Typo.caption.weight(.bold))
                    .foregroundStyle(DS.Palette.accentCyan)
            }
            Text(event.title)
                .font(DS.Typo.display)
                .foregroundStyle(DS.Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Label(Fmt.eventRange(event.start, event.end), systemImage: "clock")
                .font(DS.Typo.subBody)
                .foregroundStyle(DS.Palette.textSecondary)
            if let location = event.location {
                Label(location, systemImage: "mappin.and.ellipse")
                    .font(DS.Typo.subBody)
                    .foregroundStyle(DS.Palette.textSecondary)
            }
        }
    }

    private func conflictCard(_ conflicts: [Event]) -> some View {
        GlassCard(variant: .flat) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Label("Schedule conflict", systemImage: "exclamationmark.triangle.fill")
                    .font(DS.Typo.caption.weight(.bold))
                    .foregroundStyle(DS.Palette.warning)
                ForEach(conflicts) { other in
                    Text("Overlaps with \(other.title) (\(Fmt.time.string(from: other.start)))")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                }
            }
        }
    }

    private func rsvpCard(_ vm: EventDetailViewModel) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text("Your RSVP")
                    .font(DS.Typo.caption.weight(.bold))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .textCase(.uppercase)
                HStack(spacing: DS.Spacing.xs) {
                    rsvpButton(vm, status: .going, label: "Going", symbol: "checkmark.circle.fill", tint: DS.Palette.success)
                    rsvpButton(vm, status: .interested, label: "Interested", symbol: "star.circle.fill", tint: DS.Palette.fblaGold)
                }
                Button {
                    Task { await vm.addToCalendar() }
                } label: {
                    Label("Add to iPhone calendar", systemImage: "calendar.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PulseButtonStyle(kind: .glass, fullWidth: true))
            }
        }
    }

    private func rsvpButton(_ vm: EventDetailViewModel, status: RSVPStatus, label: String, symbol: String, tint: Color) -> some View {
        let isActive = vm.status == status
        return Button {
            vm.setStatus(isActive ? nil : status)
        } label: {
            Label(label, systemImage: symbol)
                .font(DS.Typo.subBody.weight(.semibold))
                .foregroundStyle(isActive ? Color.white : tint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(isActive ? tint : tint.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label)\(isActive ? ", selected" : "")")
        .accessibilityHint(isActive ? "Removes your RSVP" : "Sets your RSVP to \(label)")
    }

    private func remindersCard(_ vm: EventDetailViewModel) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("Remind me")
                    .font(DS.Typo.caption.weight(.bold))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .textCase(.uppercase)
                reminderToggle(vm, label: "1 week before", keyPath: \.week)
                reminderToggle(vm, label: "1 day before", keyPath: \.day)
                reminderToggle(vm, label: "1 hour before", keyPath: \.hour)
                if vm.remindersDenied {
                    Text("Notifications are off for Pulse — enable them in Settings to get these.")
                        .font(DS.Typo.micro)
                        .foregroundStyle(DS.Palette.warning)
                }
            }
        }
    }

    private func reminderToggle(_ vm: EventDetailViewModel, label: String, keyPath: WritableKeyPath<ReminderRule, Bool>) -> some View {
        Toggle(label, isOn: Binding(
            get: { vm.rule[keyPath: keyPath] },
            set: { newValue in
                var rule = vm.rule
                rule[keyPath: keyPath] = newValue
                vm.updateRule(rule)
                Haptics.tap()
            }
        ))
        .font(DS.Typo.subBody)
        .foregroundStyle(DS.Palette.textPrimary)
        .tint(DS.Palette.fblaBlue)
    }

    private var detailsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text("About")
                    .font(DS.Typo.caption.weight(.bold))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .textCase(.uppercase)
                Text(event.details)
                    .font(DS.Typo.body)
                    .foregroundStyle(DS.Palette.textPrimary)
                    .lineSpacing(3)
            }
        }
    }

    private func mapCard(latitude: Double, longitude: Double) -> some View {
        Map(initialPosition: .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
        ))) {
            Marker(event.title, coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
                .tint(DS.Palette.fblaBlue)
        }
        .frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                .strokeBorder(DS.Palette.glassEdge, lineWidth: 1)
        )
        .accessibilityLabel("Map showing \(event.location ?? event.title)")
    }

    private var coachCard: some View {
        GlassCard(variant: .elevated) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "mic.badge.plus")
                    .font(.system(size: 24))
                    .foregroundStyle(DS.Palette.accentCyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prep with Pitch Coach")
                        .font(DS.Typo.body.weight(.semibold))
                        .foregroundStyle(DS.Palette.textPrimary)
                    Text("Rehearse \(event.competitiveEventName ?? "your event") and get scored feedback.")
                        .font(DS.Typo.caption)
                        .foregroundStyle(DS.Palette.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(DS.Palette.textTertiary)
            }
        }
        .onTapGesture {
            Haptics.tap()
            showCoach = true
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens Pitch Coach")
    }
}
