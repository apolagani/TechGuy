import Foundation

/// Aggregates the Chapter Pulse dashboard reads in one pass (PRD §6.5).
/// All series are deterministic functions of the seeded world, so the
/// dashboard is identical in every demo run.
struct DayCount: Identifiable, Hashable, Sendable {
    var day: Date
    var count: Int

    var id: Date { day }
}

struct WeekValue: Identifiable, Hashable, Sendable {
    var weekStart: Date
    var value: Double

    var id: Date { weekStart }
}

struct CategoryCount: Identifiable, Hashable, Sendable {
    var category: EventCategory
    var count: Int

    var id: EventCategory { category }
}

struct ChapterMetrics: Hashable, Sendable {
    var totalMembers: Int
    var activeThisWeek: Int
    var rsvpRate: Double                 // 0...1
    var weeklyActive: [DayCount]         // last 7 days
    var engagementTrend: [WeekValue]     // last 8 weeks, 0...1
    var rsvpMix: [CategoryCount]
    var socialReach: Int
    var healthScore: Int                 // 0...100 headline number
}

enum ChapterMetricsBuilder {
    static func build(
        chapter: Chapter,
        members: [Member],
        events: [Event],
        announcements: [Announcement],
        now: Date = .now
    ) -> ChapterMetrics {
        let chapterMembers = members.filter { $0.chapterId == chapter.id }
        var rng = SplitMix64(seed: UInt64(truncatingIfNeeded: chapter.id.hashValue) ^ 0xC0FFEE)

        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let weeklyActive: [DayCount] = (0..<7).reversed().map { back in
            let day = cal.date(byAdding: .day, value: -back, to: today)!
            let base = Double(chapterMembers.count) * (0.25 + rng.double01() * 0.45)
            return DayCount(day: day, count: Int(base))
        }

        let engagementTrend: [WeekValue] = (0..<8).reversed().map { back in
            let week = cal.date(byAdding: .weekOfYear, value: -back, to: today)!
            // Gentle upward drift + noise — reads like a chapter finding its feet.
            let value = min(1, 0.35 + Double(7 - back) * 0.05 + rng.double01() * 0.15)
            return WeekValue(weekStart: week, value: value)
        }

        let chapterEvents = events.filter { $0.chapterId == chapter.id || $0.scope != .chapter }
        let mix = EventCategory.allCases.compactMap { category -> CategoryCount? in
            let count = chapterEvents.filter { $0.category == category }.count
            return count > 0 ? CategoryCount(category: category, count: count) : nil
        }

        let chapterPosts = announcements.filter { $0.chapterId == chapter.id }
        let reach = chapterPosts.reduce(0) { $0 + $1.reactionCount * 7 + $1.comments.count * 11 }

        let activeThisWeek = weeklyActive.map(\.count).max() ?? 0
        let rsvpRate = 0.4 + rng.double01() * 0.35
        let health = Int(
            (Double(activeThisWeek) / Double(max(chapterMembers.count, 1))) * 40
                + rsvpRate * 30
                + (engagementTrend.last?.value ?? 0) * 30
        )

        return ChapterMetrics(
            totalMembers: chapterMembers.count,
            activeThisWeek: activeThisWeek,
            rsvpRate: rsvpRate,
            weeklyActive: weeklyActive,
            engagementTrend: engagementTrend,
            rsvpMix: mix,
            socialReach: reach,
            healthScore: min(100, health)
        )
    }
}
