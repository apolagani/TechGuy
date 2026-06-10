import Testing
import Foundation
@testable import Pulse

@Suite("Streak engine — the only way to move a streak is logging in")
struct StreakTests {
    private func day(_ string: String) -> Date {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: string)!
    }

    @Test func firstLoginStartsAtOne() {
        let state = StreakEngine.advance(StreakState(), loginAt: day("2026-06-01T15:00:00Z"))
        #expect(state.count == 1)
        #expect(state.best == 1)
    }

    @Test func consecutiveDaysIncrement() {
        var state = StreakEngine.advance(StreakState(), loginAt: day("2026-06-01T15:00:00Z"))
        state = StreakEngine.advance(state, loginAt: day("2026-06-02T03:00:00Z"))
        state = StreakEngine.advance(state, loginAt: day("2026-06-03T23:59:00Z"))
        #expect(state.count == 3)
        #expect(state.best == 3)
    }

    @Test func sameDayIsIdempotent() {
        var state = StreakEngine.advance(StreakState(), loginAt: day("2026-06-01T08:00:00Z"))
        state = StreakEngine.advance(state, loginAt: day("2026-06-01T21:00:00Z"))
        #expect(state.count == 1)
    }

    @Test func gapResetsButKeepsBest() {
        var state = StreakState()
        for dayIndex in 1...5 {
            state = StreakEngine.advance(state, loginAt: day(String(format: "2026-06-%02dT12:00:00Z", dayIndex)))
        }
        #expect(state.count == 5)
        state = StreakEngine.advance(state, loginAt: day("2026-06-09T12:00:00Z"))
        #expect(state.count == 1)
        #expect(state.best == 5)
    }

    @Test func clockRollbackCannotFarmStreaks() {
        var state = StreakEngine.advance(StreakState(), loginAt: day("2026-06-10T12:00:00Z"))
        state = StreakEngine.advance(state, loginAt: day("2026-06-08T12:00:00Z"))
        #expect(state.count == 1)
    }
}
