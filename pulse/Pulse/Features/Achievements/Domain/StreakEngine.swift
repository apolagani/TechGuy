import Foundation

/// Daily login streak rules. Pure and side-effect free; the only way to move
/// a streak is `advance(_:loginAt:)` — there is deliberately no API to set a
/// count directly (PRD §8.2: "streak resets cannot be manually set").
/// Unit-tested in StreakTests.
struct StreakState: Hashable, Codable, Sendable {
    var count: Int = 0
    var best: Int = 0
    var lastLoginDay: Date? = nil
}

enum StreakEngine {
    /// Day comparisons use a fixed UTC gregorian calendar so a streak can't
    /// be farmed (or lost) by hopping time zones mid-trip.
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    static func advance(_ state: StreakState, loginAt: Date) -> StreakState {
        var next = state
        let today = calendar.startOfDay(for: loginAt)

        guard let last = state.lastLoginDay.map(calendar.startOfDay(for:)) else {
            next.count = 1
            next.best = max(state.best, 1)
            next.lastLoginDay = today
            return next
        }

        let dayGap = calendar.dateComponents([.day], from: last, to: today).day ?? 0
        switch dayGap {
        case 0:
            return state                       // same day — no change
        case 1:
            next.count = state.count + 1       // consecutive day
        default:
            next.count = 1                     // gap (or clock rollback) — reset
        }
        next.best = max(next.best, next.count)
        next.lastLoginDay = today
        return next
    }
}
