import Foundation

/// Semantic validation (PRD §8.2): the input is well-formed — but does it
/// make sense? These rules need world context (chapters, dates), so they
/// take it as parameters and stay pure. Error copy is deliberately specific:
/// never "invalid email", always what to do about it. Tested in ValidationTests.
enum Semantic {

    /// Generic K-12 / higher-ed suffixes accepted in addition to the explicit
    /// per-chapter domain allowlist.
    static let schoolSuffixes = [".edu", ".k12.nv.us", ".k12.ca.us", ".k12.tx.us", ".k12.ga.us", ".k12.il.us"]

    /// Email must belong to a recognized school domain (PRD's example rule).
    static func schoolEmail(_ email: String, chapters: [Chapter]) -> String? {
        guard let domain = email.split(separator: "@").last.map(String.init)?.lowercased() else {
            return "Enter a full email address."
        }
        let known = chapters.flatMap(\.emailDomains).map { $0.lowercased() }
        if known.contains(domain) { return nil }
        if schoolSuffixes.contains(where: { domain.hasSuffix($0) }) { return nil }
        return "We don't recognize \(domain) as a school domain. Use your school email, or ask your adviser to register your chapter."
    }

    /// High-school division range, padded one year each side for early
    /// starters and super-seniors (PRD: 12–22).
    static func birthdate(_ birthdate: Date, now: Date = .now) -> String? {
        let years = Calendar.current.dateComponents([.year], from: birthdate, to: now).year ?? 0
        if years < 12 { return "FBLA's high school division starts at age 12 — check the year you entered." }
        if years > 22 { return "That birthdate puts you over the high school division age range — check the year." }
        return nil
    }

    /// The selected chapter must match the school the email domain implies.
    static func chapterMatchesEmail(chapterId: String, email: String, chapters: [Chapter]) -> String? {
        guard let domain = email.split(separator: "@").last.map(String.init)?.lowercased() else { return nil }
        guard let owner = chapters.first(where: { $0.emailDomains.contains(domain) }) else {
            return nil // unknown domain: schoolEmail() already governs this case
        }
        if owner.id != chapterId {
            return "That email belongs to \(owner.school) — pick the \(owner.name) chapter, or use your own school email."
        }
        return nil
    }

    /// Privacy rule: bios are public, so they can't carry phone numbers or
    /// external links.
    static func bioPrivacy(_ bio: String) -> String? {
        let lowered = bio.lowercased()
        if lowered.range(of: #"(\+?1[\s.-]?)?(\(?\d{3}\)?[\s.-]?)\d{3}[\s.-]?\d{4}"#, options: .regularExpression) != nil {
            return "Bios are public — remove the phone number. Connections can request your contact info instead."
        }
        if lowered.range(of: #"(https?://|www\.)\S+"#, options: .regularExpression) != nil {
            return "Bios are public — links aren't allowed. Add socials to your chapter page instead."
        }
        return nil
    }

    /// You can't RSVP to history.
    static func rsvpTiming(event: Event, now: Date = .now) -> String? {
        if event.end < now {
            return "\(event.title) already ended — you can't RSVP to a past event."
        }
        return nil
    }
}
