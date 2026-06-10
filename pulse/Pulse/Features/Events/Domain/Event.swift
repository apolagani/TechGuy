import Foundation

enum EventCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case conference, competition, chapterMeeting, deadline, webinar

    var id: String { rawValue }
    var label: String {
        switch self {
        case .conference: return "Conference"
        case .competition: return "Competition"
        case .chapterMeeting: return "Chapter Meeting"
        case .deadline: return "Deadline"
        case .webinar: return "Webinar"
        }
    }

    var symbol: String {
        switch self {
        case .conference: return "building.columns.fill"
        case .competition: return "trophy.fill"
        case .chapterMeeting: return "person.3.fill"
        case .deadline: return "exclamationmark.circle.fill"
        case .webinar: return "video.fill"
        }
    }
}

enum EventScope: String, Codable, CaseIterable, Identifiable, Sendable {
    case chapter, state, national

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

struct Event: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var title: String
    var details: String
    var category: EventCategory
    var scope: EventScope
    var start: Date
    var end: Date
    var location: String?
    var latitude: Double?
    var longitude: Double?
    var chapterId: String?
    /// When set, this is a competitive event and Event Detail offers a
    /// "Prep with Pitch Coach" session for it (PRD §5.2).
    var competitiveEventName: String?
}

enum RSVPStatus: String, Codable, CaseIterable, Sendable {
    case going, interested, declined

    var label: String { rawValue.capitalized }
}

/// Which reminders the member wants for one event (PRD: 1 week / 1 day /
/// 1 hour, configurable per event).
struct ReminderRule: Hashable, Codable, Sendable {
    var week = false
    var day = true
    var hour = false

    var isAny: Bool { week || day || hour }
}

protocol EventRepository: Sendable {
    func events() async throws -> [Event]
    func event(id: String) async throws -> Event?
}
