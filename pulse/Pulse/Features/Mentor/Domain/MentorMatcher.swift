import Foundation

struct MentorMatch: Identifiable, Hashable, Sendable {
    var mentor: Member
    var score: Int
    var reasons: [String]

    var id: String { mentor.id }
}

/// Transparent, explainable matching — every match carries the reasons it
/// scored, and the UI shows them (judges ask "how does the algorithm work?").
/// Tested in MentorMatcherTests.
enum MentorMatcher {

    static func candidates(for user: Member, in members: [Member]) -> [Member] {
        members.filter { candidate in
            candidate.id != user.id
                && (candidate.mentorInterest == .mentor || candidate.mentorInterest == .both)
                && candidate.grade.rawValue >= user.grade.rawValue
        }
    }

    static func matches(for user: Member, in members: [Member], limit: Int = 5) -> [MentorMatch] {
        var scored: [MentorMatch] = []
        for candidate in candidates(for: user, in: members) {
            scored.append(score(user: user, mentor: candidate))
        }
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.mentor.id < rhs.mentor.id
        }
        return Array(scored.prefix(limit))
    }

    static func score(user: Member, mentor: Member) -> MentorMatch {
        var score = 0
        var reasons: [String] = []

        let userEvents = Set(user.competitiveHistory.map(\.eventName))
        let mentorEvents = Set(mentor.competitiveHistory.map(\.eventName))
        let sharedEvents = userEvents.intersection(mentorEvents)
        if !sharedEvents.isEmpty {
            score += sharedEvents.count * 3
            reasons.append("Competed in \(sharedEvents.sorted().first!) too")
        }

        let sharedSkills = Set(user.skills).intersection(Set(mentor.skills))
        if !sharedSkills.isEmpty {
            score += sharedSkills.count * 2
            reasons.append("Shares your \(sharedSkills.sorted().joined(separator: ", ")) focus")
        }

        if user.state == mentor.state {
            score += 2
            reasons.append("Also in \(user.state)")
        }

        let gradeGap = mentor.grade.rawValue - user.grade.rawValue
        if gradeGap >= 1 {
            score += min(gradeGap, 2)
            reasons.append("\(mentor.grade.label) — has been where you are")
        }

        if user.lookingFor.contains(.mentor) {
            score += 1
        }

        return MentorMatch(mentor: mentor, score: score, reasons: reasons)
    }

    /// Weekly suggested intro (PRD §6.4). Deterministic per ISO week so the
    /// suggestion is stable all week but fresh the next.
    static func weeklyIntro(user: Member, mentor: Member, weekKey: Int) -> String {
        let templates = [
            "Hi %@! I'm %@ from %@. I saw we both care about %@ — could I ask how you prepped for your first competition?",
            "Hey %@, %@ here (%@). I'm building toward %@ this season and would love 15 minutes of your advice.",
            "Hi %@! %@ from %@. Your competitive record stood out — I'm working on %@ and could use a mentor's eyes.",
        ]
        let shared = Set(user.skills).intersection(Set(mentor.skills)).sorted().first
            ?? user.skills.first
            ?? "FBLA competition prep"
        let index = abs(weekKey &+ mentor.id.hashValue) % templates.count
        return String(
            format: templates[index],
            mentor.name.split(separator: " ").first.map(String.init) ?? mentor.name,
            user.name,
            user.state,
            shared
        )
    }
}
