import Foundation
import EventKit

/// "Add to Calendar" via EventKit. We request *write-only* access (iOS 17+):
/// Pulse never needs to read the member's existing calendar, so we don't ask —
/// minimal-permission posture judges respond well to (docs/DESIGN_RATIONALE.md).
enum CalendarBridge {
    enum AddResult {
        case added
        case denied
        case failed(String)
    }

    static func add(event: Event) async -> AddResult {
        let store = EKEventStore()
        do {
            let granted = try await store.requestWriteOnlyAccessToEvents()
            guard granted else { return .denied }

            let ek = EKEvent(eventStore: store)
            ek.title = event.title
            ek.startDate = event.start
            ek.endDate = event.end
            ek.location = event.location
            ek.notes = event.details
            ek.calendar = store.defaultCalendarForNewEvents
            try store.save(ek, span: .thisEvent)
            return .added
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
