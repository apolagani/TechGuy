import Foundation
import UserNotifications

/// Local notification reminders for events (PRD §5.2: 1 week / 1 day / 1 hour,
/// configurable per event). Fully on-device — no push servers (PRD §17).
enum ReminderScheduler {

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        @unknown default:
            return false
        }
    }

    /// Replaces all reminders for one event with the given rule. Identifiers
    /// are deterministic (`evt-<id>-<n>`) so re-syncing is idempotent.
    static func sync(event: Event, rule: ReminderRule, enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        let ids = (0..<3).map { "evt-\(event.id)-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard enabled, rule.isAny else { return }

        let dates = EventLogic.reminderDates(for: event, rule: rule)
        for (index, fireDate) in dates.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = event.title
            content.body = "Starts \(Fmt.countdown(to: event.start, from: fireDate)) · \(Fmt.eventRange(event.start, event.end))"
            content.sound = .default
            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: fireDate
            )
            let request = UNNotificationRequest(
                identifier: "evt-\(event.id)-\(index)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
            try? await center.add(request)
        }
    }
}
