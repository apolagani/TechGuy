import Testing
import Foundation
@testable import Pulse

@Suite("Event scheduling logic")
struct EventLogicTests {
    private func event(_ id: String, startHour: Double, endHour: Double) -> Event {
        let base = ISO8601DateFormatter().date(from: "2026-06-20T00:00:00Z")!
        return Event(
            id: id, title: id, details: "", category: .chapterMeeting, scope: .chapter,
            start: base.addingTimeInterval(startHour * 3600),
            end: base.addingTimeInterval(endHour * 3600),
            location: nil, latitude: nil, longitude: nil, chapterId: nil, competitiveEventName: nil
        )
    }

    @Test func overlapDetection() {
        #expect(EventLogic.overlaps(event("a", startHour: 9, endHour: 11), event("b", startHour: 10, endHour: 12)))
        #expect(!EventLogic.overlaps(event("a", startHour: 9, endHour: 10), event("b", startHour: 10, endHour: 11)),
                "Back-to-back events are not a conflict")
        #expect(EventLogic.overlaps(event("a", startHour: 9, endHour: 12), event("b", startHour: 10, endHour: 11)),
                "Containment is a conflict")
    }

    @Test func conflictSweepFindsAllPairs() {
        let events = [
            event("a", startHour: 9, endHour: 11),
            event("b", startHour: 10, endHour: 12),
            event("c", startHour: 11.5, endHour: 13),
            event("d", startHour: 15, endHour: 16),
        ]
        let pairs = EventLogic.conflicts(in: events)
        let ids = Set(pairs.map { Set([$0.0.id, $0.1.id]) })
        #expect(ids == Set([Set(["a", "b"]), Set(["b", "c"])]))
    }

    @Test func nextUpPrefersRSVPdEvents() {
        let now = ISO8601DateFormatter().date(from: "2026-06-20T08:00:00Z")!
        let events = [
            event("soon", startHour: 9, endHour: 10),
            event("rsvpd", startHour: 14, endHour: 15),
        ]
        #expect(EventLogic.nextUp(events: events, rsvpdIds: ["rsvpd"], now: now)?.id == "rsvpd")
        #expect(EventLogic.nextUp(events: events, rsvpdIds: [], now: now)?.id == "soon")
    }

    @Test func reminderDatesDropPastOffsets() {
        let now = ISO8601DateFormatter().date(from: "2026-06-20T08:00:00Z")!
        let tomorrow = event("e", startHour: 30, endHour: 31)   // starts in 22h... offset math below
        // Event starts 2026-06-21T06:00Z: the 1-week reminder is already past,
        // the 1-day reminder (06-20T06:00Z) is past too, the 1-hour one is valid.
        let rule = ReminderRule(week: true, day: true, hour: true)
        let dates = EventLogic.reminderDates(for: tomorrow, rule: rule, now: now)
        #expect(dates.count == 1)
    }
}
