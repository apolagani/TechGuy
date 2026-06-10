import Foundation

/// Badge catalog. Each achievement renders as a 3D medallion in the profile
/// trophy cabinet; the geometric shape encodes the category (PRD §11.2).
enum AchievementKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case foundingPulse      // completed onboarding
    case firstRSVP
    case firstCompetition   // RSVP'd to a competition
    case chapterRegular     // RSVP'd to a chapter meeting
    case rehearsalNovice    // 1 Pitch Coach session
    case rehearsalPro       // 5 Pitch Coach sessions
    case connector          // 5 connections
    case mentorMatched
    case streakWeek         // 7-day streak
    case streakMonth        // 30-day streak

    var id: String { rawValue }

    var title: String {
        switch self {
        case .foundingPulse: return "Founding Pulse"
        case .firstRSVP: return "First Commitment"
        case .firstCompetition: return "Competitor"
        case .chapterRegular: return "Chapter Regular"
        case .rehearsalNovice: return "First Rehearsal"
        case .rehearsalPro: return "Stage Ready"
        case .connector: return "Connector"
        case .mentorMatched: return "Matched Up"
        case .streakWeek: return "On Fire · 7 Days"
        case .streakMonth: return "Unstoppable · 30 Days"
        }
    }

    var story: String {
        switch self {
        case .foundingPulse: return "You joined Pulse and set up your member profile."
        case .firstRSVP: return "You RSVP'd to your first FBLA event."
        case .firstCompetition: return "You signed up for your first competitive event."
        case .chapterRegular: return "You committed to a chapter meeting. Chapters run on people who show up."
        case .rehearsalNovice: return "You completed your first Pitch Coach rehearsal."
        case .rehearsalPro: return "Five rehearsals down. Judges can hear the difference."
        case .connector: return "You built a network of five FBLA connections."
        case .mentorMatched: return "You matched with a mentor through Mentor Match."
        case .streakWeek: return "You opened Pulse seven days in a row."
        case .streakMonth: return "Thirty straight days of staying engaged."
        }
    }

    /// Medallion geometry in the 3D cabinet — shape encodes category.
    enum MedallionShape: String, Sendable {
        case icosahedron   // milestones
        case octahedron    // events
        case tetrahedron   // practice
        case torus         // community
    }

    var shape: MedallionShape {
        switch self {
        case .foundingPulse, .streakWeek, .streakMonth: return .icosahedron
        case .firstRSVP, .firstCompetition, .chapterRegular: return .octahedron
        case .rehearsalNovice, .rehearsalPro: return .tetrahedron
        case .connector, .mentorMatched: return .torus
        }
    }

    var symbol: String {
        switch self {
        case .foundingPulse: return "sparkles"
        case .firstRSVP: return "checkmark.seal.fill"
        case .firstCompetition: return "trophy.fill"
        case .chapterRegular: return "person.3.fill"
        case .rehearsalNovice: return "mic.fill"
        case .rehearsalPro: return "waveform"
        case .connector: return "link"
        case .mentorMatched: return "person.2.fill"
        case .streakWeek: return "flame.fill"
        case .streakMonth: return "flame.circle.fill"
        }
    }
}

struct Achievement: Identifiable, Hashable, Codable, Sendable {
    var kind: AchievementKind
    var earnedAt: Date

    var id: String { kind.rawValue }
}
