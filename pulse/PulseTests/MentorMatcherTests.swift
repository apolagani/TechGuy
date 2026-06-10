import Testing
import Foundation
@testable import Pulse

@Suite("Mentor matching — explainable scoring")
struct MentorMatcherTests {
    private func member(
        _ id: String, grade: GradeLevel, state: String = "NV",
        skills: [String] = [], events: [String] = [],
        interest: MentorInterest = .mentor
    ) -> Member {
        Member(
            id: id, name: "Member \(id)", pronouns: nil, chapterId: "ch-0", state: state,
            grade: grade, role: .member, email: "\(id)@school.k12.nv.us",
            skills: skills, lookingFor: [.mentor], mentorInterest: interest,
            bio: "", competitiveHistory: events.map {
                CompetitiveRecord(eventName: $0, year: 2025, level: "State", placement: nil)
            },
            avatarSeed: 1, privacy: PrivacySettings(), joinedAt: .now
        )
    }

    @Test func onlyMentorsAtOrAboveGradeQualify() {
        let me = member("me", grade: .sophomore, interest: .mentee)
        let pool = [
            member("freshman-mentor", grade: .freshman),
            member("senior-mentor", grade: .senior),
            member("senior-no-interest", grade: .senior, interest: .none),
        ]
        let ids = MentorMatcher.candidates(for: me, in: pool).map(\.id)
        #expect(ids == ["senior-mentor"])
    }

    @Test func sharedHistoryOutranksGeographyAlone() {
        let me = member("me", grade: .sophomore, skills: ["Coding"], events: ["Mobile Application Development"], interest: .mentee)
        let sharedEvent = member("shared", grade: .senior, state: "GA",
                                 skills: ["Finance"], events: ["Mobile Application Development"])
        let sameStateOnly = member("local", grade: .senior, state: "NV")
        let matches = MentorMatcher.matches(for: me, in: [sharedEvent, sameStateOnly])
        #expect(matches.first?.mentor.id == "shared")
        #expect(matches.first?.reasons.contains { $0.contains("Mobile Application Development") } == true)
    }

    @Test func reasonsExplainEveryScoreComponent() {
        let me = member("me", grade: .sophomore, skills: ["Coding", "Finance"], interest: .mentee)
        let mentor = member("mentor", grade: .senior, skills: ["Coding"])
        let match = MentorMatcher.score(user: me, mentor: mentor)
        #expect(match.score > 0)
        #expect(!match.reasons.isEmpty)
    }

    @Test func weeklyIntroIsStableWithinAWeek() {
        let me = member("me", grade: .sophomore, skills: ["Coding"], interest: .mentee)
        let mentor = member("mentor", grade: .senior, skills: ["Coding"])
        let a = MentorMatcher.weeklyIntro(user: me, mentor: mentor, weekKey: 202625)
        let b = MentorMatcher.weeklyIntro(user: me, mentor: mentor, weekKey: 202625)
        #expect(a == b)
        #expect(a.contains("Member me"))
    }
}
