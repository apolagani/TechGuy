import Foundation

/// Pure scheduling logic — unit-tested in PulseTests/ConflictTests.swift.
enum EventLogic {

    /// Two events conflict when their time ranges overlap (touching
    /// boundaries — one ends exactly when the next starts — is allowed).
    static func overlaps(_ a: Event, _ b: Event) -> Bool {
        a.start < b.end && b.start < a.end
    }

    /// All conflicting pairs among the given events. O(n log n) sweep:
    /// sort by start, compare each event only against its successors until
    /// starts pass the current end.
    static func conflicts(in events: [Event]) -> [(Event, Event)] {
        let sorted = events.sorted { $0.start < $1.start }
        var result: [(Event, Event)] = []
        for i in sorted.indices {
            var j = i + 1
            while j < sorted.count, sorted[j].start < sorted[i].end {
                result.append((sorted[i], sorted[j]))
                j += 1
            }
        }
        return result
    }

    static func upcoming(_ events: [Event], from now: Date = .now) -> [Event] {
        events.filter { $0.end >= now }.sorted { $0.start < $1.start }
    }

    /// The "Next Up" hero: the soonest upcoming event the member has RSVP'd
    /// to; if none, the soonest upcoming event overall.
    static func nextUp(events: [Event], rsvpdIds: Set<String>, now: Date = .now) -> Event? {
        let up = upcoming(events, from: now)
        return up.first { rsvpdIds.contains($0.id) } ?? up.first
    }

    static func eventsByDay(_ events: [Event], calendar: Calendar = .current) -> [Date: [Event]] {
        Dictionary(grouping: events) { calendar.startOfDay(for: $0.start) }
    }

    /// Reminder fire dates for an event under a rule, dropping ones already
    /// in the past. Pure — the notification scheduler consumes this.
    static func reminderDates(for event: Event, rule: ReminderRule, now: Date = .now) -> [Date] {
        var offsets: [TimeInterval] = []
        if rule.week { offsets.append(-7 * 24 * 3600) }
        if rule.day { offsets.append(-24 * 3600) }
        if rule.hour { offsets.append(-3600) }
        return offsets
            .map { event.start.addingTimeInterval($0) }
            .filter { $0 > now }
    }
}
