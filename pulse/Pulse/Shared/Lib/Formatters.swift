import Foundation

/// Date/text formatting helpers. Formatters are cached — they are expensive
/// to create and feed cells in scrolling lists.
enum Fmt {
    static let monthDay: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()

    static let weekdayShort: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    static let time: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    static let full: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .full
        f.timeStyle = .short
        return f
    }()

    static let monthYear: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    private static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    static func ago(_ date: Date, from now: Date = .now) -> String {
        relative.localizedString(for: date, relativeTo: now)
    }

    /// "Wed, Jun 17 · 9:00 AM – 11:30 AM"
    static func eventRange(_ start: Date, _ end: Date) -> String {
        "\(weekdayShort.string(from: start)), \(monthDay.string(from: start)) · \(time.string(from: start)) – \(time.string(from: end))"
    }

    /// Countdown phrasing for the Next Up hero: "in 3 days", "tomorrow", "today".
    static func countdown(to date: Date, from now: Date = .now) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
        switch days {
        case ..<0: return "ended"
        case 0: return "today"
        case 1: return "tomorrow"
        case 2...13: return "in \(days) days"
        default: return "in \(days / 7) weeks"
        }
    }

    static func initials(_ name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? "?"
        let last = parts.count > 1 ? parts.last?.first.map(String.init) ?? "" : ""
        return (first + last).uppercased()
    }

    /// Stable key for "this week" (mentor weekly intro is deterministic per week).
    static func weekKey(_ date: Date = .now) -> Int {
        let cal = Calendar(identifier: .iso8601)
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return (comps.yearForWeekOfYear ?? 0) * 100 + (comps.weekOfYear ?? 0)
    }
}
