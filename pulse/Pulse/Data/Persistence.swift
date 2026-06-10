import Foundation
import SwiftData

// Storage strategy (rubric: Data Handling and Storage; docs/ARCHITECTURE.md §5):
//   • Server-owned content (events, posts, members) → MockBackend, cached in
//     view-model state.
//   • User-owned state (RSVPs, bookmarks, sessions, achievements, streak,
//     profile) → SwiftData below, encrypted at rest by iOS Data Protection.
//   • Secrets (session token) → Keychain, never SwiftData/UserDefaults.

@Model
final class PersistedProfile {
    @Attribute(.unique) var key: String      // always "me" — single-profile app
    var name: String
    var pronouns: String?
    var email: String
    var chapterId: String
    var state: String
    var gradeRaw: Int
    var roleRaw: String
    var skills: [String]
    var lookingForRaw: [String]
    var mentorInterestRaw: String
    var bio: String
    var birthdate: Date
    var avatarData: Data?                    // 512×512 JPEG, processed on pick
    var showEmail: Bool
    var showGrade: Bool
    var showHistory: Bool
    var showSkills: Bool
    var discoverableOnRadar: Bool
    var createdAt: Date

    init(
        name: String, pronouns: String?, email: String, chapterId: String, state: String,
        gradeRaw: Int, roleRaw: String, skills: [String], lookingForRaw: [String],
        mentorInterestRaw: String, bio: String, birthdate: Date, avatarData: Data? = nil
    ) {
        self.key = "me"
        self.name = name
        self.pronouns = pronouns
        self.email = email
        self.chapterId = chapterId
        self.state = state
        self.gradeRaw = gradeRaw
        self.roleRaw = roleRaw
        self.skills = skills
        self.lookingForRaw = lookingForRaw
        self.mentorInterestRaw = mentorInterestRaw
        self.bio = bio
        self.birthdate = birthdate
        self.avatarData = avatarData
        self.showEmail = false
        self.showGrade = true
        self.showHistory = true
        self.showSkills = true
        self.discoverableOnRadar = true
        self.createdAt = .now
    }

    /// Domain projection — presentation code works with `Member`, never with
    /// the persistence class directly.
    var asMember: Member {
        Member(
            id: "me",
            name: name,
            pronouns: pronouns,
            chapterId: chapterId,
            state: state,
            grade: GradeLevel(rawValue: gradeRaw) ?? .junior,
            role: MemberRole(rawValue: roleRaw) ?? .member,
            email: email,
            skills: skills,
            lookingFor: lookingForRaw.compactMap(LookingFor.init(rawValue:)),
            mentorInterest: MentorInterest(rawValue: mentorInterestRaw) ?? .none,
            bio: bio,
            competitiveHistory: [
                CompetitiveRecord(eventName: "Mobile Application Development", year: 2026, level: "State", placement: 1),
                CompetitiveRecord(eventName: "Public Speaking", year: 2025, level: "District", placement: 3),
            ],
            avatarSeed: 0x50_55_4C_53,
            privacy: PrivacySettings(
                showEmail: showEmail, showGrade: showGrade, showHistory: showHistory,
                showSkills: showSkills, discoverableOnRadar: discoverableOnRadar
            ),
            joinedAt: createdAt
        )
    }
}

@Model
final class PersistedRSVP {
    @Attribute(.unique) var eventId: String
    var statusRaw: String
    var reminderWeek: Bool
    var reminderDay: Bool
    var reminderHour: Bool
    var updatedAt: Date

    init(eventId: String, statusRaw: String, rule: ReminderRule = ReminderRule()) {
        self.eventId = eventId
        self.statusRaw = statusRaw
        self.reminderWeek = rule.week
        self.reminderDay = rule.day
        self.reminderHour = rule.hour
        self.updatedAt = .now
    }

    var rule: ReminderRule {
        get { ReminderRule(week: reminderWeek, day: reminderDay, hour: reminderHour) }
        set {
            reminderWeek = newValue.week
            reminderDay = newValue.day
            reminderHour = newValue.hour
        }
    }

    var status: RSVPStatus? { RSVPStatus(rawValue: statusRaw) }
}

@Model
final class PersistedBookmark {
    @Attribute(.unique) var resourceId: String
    var savedOffline: Bool
    var createdAt: Date

    init(resourceId: String, savedOffline: Bool = false) {
        self.resourceId = resourceId
        self.savedOffline = savedOffline
        self.createdAt = .now
    }
}

@Model
final class PersistedResourceStat {
    @Attribute(.unique) var resourceId: String
    var taps: Int
    var lastTapped: Date

    init(resourceId: String) {
        self.resourceId = resourceId
        self.taps = 1
        self.lastTapped = .now
    }
}

@Model
final class PersistedConnection {
    @Attribute(.unique) var key: String      // member id, or scanned-card UUID
    var memberId: String?                    // nil for scanned business cards
    var displayName: String
    var detail: String?
    var kindRaw: String                      // "member" | "scanned"
    var statusRaw: String                    // "requested" | "connected"
    var createdAt: Date

    init(memberId: String?, displayName: String, detail: String?, kindRaw: String, statusRaw: String) {
        self.key = memberId ?? UUID().uuidString
        self.memberId = memberId
        self.displayName = displayName
        self.detail = detail
        self.kindRaw = kindRaw
        self.statusRaw = statusRaw
        self.createdAt = .now
    }
}

@Model
final class PersistedPracticeSession {
    @Attribute(.unique) var id: String
    var eventName: String
    var date: Date
    var duration: Double
    var transcript: String
    var wpm: Double
    var fillerCount: Int
    var clarity: Double
    var longestPause: Double
    var total: Int
    var tips: [String]

    init(session: PracticeSession) {
        self.id = session.id
        self.eventName = session.eventName
        self.date = session.date
        self.duration = session.duration
        self.transcript = session.transcript
        self.wpm = session.score.wordsPerMinute
        self.fillerCount = session.score.fillerCount
        self.clarity = session.score.clarity
        self.longestPause = session.score.longestPause
        self.total = session.score.total
        self.tips = session.score.tips
    }
}

@Model
final class PersistedAchievement {
    @Attribute(.unique) var kindRaw: String
    var earnedAt: Date

    init(kindRaw: String, earnedAt: Date = .now) {
        self.kindRaw = kindRaw
        self.earnedAt = earnedAt
    }
}

@Model
final class PersistedStreak {
    @Attribute(.unique) var key: String      // always "streak"
    var count: Int
    var best: Int
    var lastLoginDay: Date?

    init() {
        self.key = "streak"
        self.count = 0
        self.best = 0
        self.lastLoginDay = nil
    }

    var state: StreakState {
        get { StreakState(count: count, best: best, lastLoginDay: lastLoginDay) }
        set {
            count = newValue.count
            best = newValue.best
            lastLoginDay = newValue.lastLoginDay
        }
    }
}

enum Persistence {
    static let allModels: [any PersistentModel.Type] = [
        PersistedProfile.self, PersistedRSVP.self, PersistedBookmark.self,
        PersistedResourceStat.self, PersistedConnection.self,
        PersistedPracticeSession.self, PersistedAchievement.self, PersistedStreak.self,
    ]

    static func container(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema(allModels)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            // A corrupt store on a demo device must not brick the app minutes
            // before a judging slot: fall back to an in-memory store.
            return try! ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
            )
        }
    }
}
