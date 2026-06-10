import Foundation

// Domain layer: pure value types, no SwiftUI/SwiftData imports.
// These entities are platform-agnostic — they could back a watchOS or web
// client without changes (see docs/ARCHITECTURE.md).

struct Chapter: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var name: String
    var school: String
    var state: String            // two-letter code, e.g. "NV"
    var advisorEmail: String
    /// School email domains used by semantic validation (chapter must match
    /// the school the email domain implies — PRD §8.2).
    var emailDomains: [String]
    var socialHandles: [SocialPlatform: String]
}

enum GradeLevel: Int, Codable, CaseIterable, Identifiable, Sendable {
    case freshman = 9, sophomore = 10, junior = 11, senior = 12

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .freshman: return "Freshman"
        case .sophomore: return "Sophomore"
        case .junior: return "Junior"
        case .senior: return "Senior"
        }
    }
}

enum MemberRole: String, Codable, CaseIterable, Sendable {
    case member, officer

    var label: String { self == .officer ? "Chapter Officer" : "Member" }
}

enum LookingFor: String, Codable, CaseIterable, Identifiable, Sendable {
    case teamMembers, studyPartners, mentor, competitionPrep

    var id: String { rawValue }
    var label: String {
        switch self {
        case .teamMembers: return "Team members"
        case .studyPartners: return "Study partners"
        case .mentor: return "A mentor"
        case .competitionPrep: return "Competition prep"
        }
    }
}

enum MentorInterest: String, Codable, CaseIterable, Identifiable, Sendable {
    case mentor, mentee, both, none

    var id: String { rawValue }
    var label: String {
        switch self {
        case .mentor: return "I can mentor"
        case .mentee: return "I want a mentor"
        case .both: return "Both"
        case .none: return "Neither right now"
        }
    }
}

struct CompetitiveRecord: Hashable, Codable, Sendable {
    var eventName: String
    var year: Int
    var level: String        // "District" | "State" | "National"
    var placement: Int?      // nil = participated
}

/// Per-field privacy toggles (PRD §5.1). Defaults are conservative for PII:
/// email starts hidden, everything else opt-out.
struct PrivacySettings: Hashable, Codable, Sendable {
    var showEmail = false
    var showGrade = true
    var showHistory = true
    var showSkills = true
    var discoverableOnRadar = true
}

struct Member: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var name: String
    var pronouns: String?
    var chapterId: String
    var state: String
    var grade: GradeLevel
    var role: MemberRole
    var email: String
    var skills: [String]
    var lookingFor: [LookingFor]
    var mentorInterest: MentorInterest
    var bio: String
    var competitiveHistory: [CompetitiveRecord]
    /// Seed for the deterministic gradient avatar (no remote images — the
    /// demo runs fully offline; see docs/DESIGN_RATIONALE.md).
    var avatarSeed: UInt64
    var privacy: PrivacySettings
    var joinedAt: Date
}

// MARK: - Repository contract (implemented in the Data layer)

protocol MemberRepository: Sendable {
    func members() async throws -> [Member]
    func member(id: String) async throws -> Member?
    func chapters() async throws -> [Chapter]
    func chapter(id: String) async throws -> Chapter?
}
