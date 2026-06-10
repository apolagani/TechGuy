import Testing
import Foundation
@testable import Pulse

@Suite("Syntactic validation (PRD §8.1)")
struct SyntacticTests {
    @Test func acceptsRealEmails() {
        #expect(Validate.email("ava.tran@students.bayline.k12.ca.us") == nil)
        #expect(Validate.email("a+tag@school.edu") == nil)
    }

    @Test func rejectsMalformedEmails() {
        #expect(Validate.email("") != nil)
        #expect(Validate.email("no-at-sign.com") != nil)
        #expect(Validate.email("two@@signs.com") != nil)
        #expect(Validate.email("trailing@dot.") != nil)
    }

    @Test func nameRules() {
        #expect(Validate.personName("Ava Tran") == nil)
        #expect(Validate.personName("Anne-Marie O'Neil") == nil)
        #expect(Validate.personName("A") != nil)
        #expect(Validate.personName("Robert; DROP TABLE") != nil)
        #expect(Validate.personName(String(repeating: "x", count: 51)) != nil)
    }

    @Test func phoneNormalization() {
        #expect(Validate.phone("(702) 555-0188") == nil)
        #expect(Validate.e164("(702) 555-0188") == "+17025550188")
        #expect(Validate.e164("1 702 555 0188") == "+17025550188")
        #expect(Validate.phone("12345") != nil)
    }

    @Test func passwordPolicy() {
        #expect(Validate.password("Str0ng!Enough#24") == nil)
        #expect(Validate.password("short1!A") != nil)          // length
        #expect(Validate.password("alllowercase1234!") != nil) // no upper
        #expect(Validate.password("NoSymbolsHere1234") != nil) // no symbol
    }
}

@Suite("Semantic validation (PRD §8.2)")
struct SemanticTests {
    let chapters = [
        Chapter(id: "ch-1", name: "Bayline FBLA", school: "Bayline High School", state: "CA",
                advisorEmail: "a@bayline.k12.ca.us",
                emailDomains: ["bayline.k12.ca.us", "students.bayline.k12.ca.us"],
                socialHandles: [:]),
        Chapter(id: "ch-2", name: "Silver Mesa FBLA", school: "Silver Mesa Academy", state: "NV",
                advisorEmail: "a@silvermesa.k12.nv.us",
                emailDomains: ["silvermesa.k12.nv.us"],
                socialHandles: [:]),
    ]

    @Test func schoolDomainAllowlist() {
        #expect(Semantic.schoolEmail("kid@students.bayline.k12.ca.us", chapters: chapters) == nil)
        #expect(Semantic.schoolEmail("kid@university.edu", chapters: chapters) == nil)
        let error = Semantic.schoolEmail("kid@gmail.com", chapters: chapters)
        #expect(error != nil)
        // Error copy must be specific, not "invalid email".
        #expect(error?.contains("gmail.com") == true)
    }

    @Test func chapterMustMatchEmailDomain() {
        #expect(Semantic.chapterMatchesEmail(chapterId: "ch-1", email: "kid@bayline.k12.ca.us", chapters: chapters) == nil)
        let mismatch = Semantic.chapterMatchesEmail(chapterId: "ch-2", email: "kid@bayline.k12.ca.us", chapters: chapters)
        #expect(mismatch?.contains("Bayline") == true)
    }

    @Test func ageWindow() {
        let now = ISO8601DateFormatter().date(from: "2026-06-10T00:00:00Z")!
        let cal = Calendar(identifier: .gregorian)
        let sixteen = cal.date(byAdding: .year, value: -16, to: now)!
        let nine = cal.date(byAdding: .year, value: -9, to: now)!
        let thirty = cal.date(byAdding: .year, value: -30, to: now)!
        #expect(Semantic.birthdate(sixteen, now: now) == nil)
        #expect(Semantic.birthdate(nine, now: now) != nil)
        #expect(Semantic.birthdate(thirty, now: now) != nil)
    }

    @Test func bioPrivacyRules() {
        #expect(Semantic.bioPrivacy("Future founder. NLC bound.") == nil)
        #expect(Semantic.bioPrivacy("text me at (702) 555-0188") != nil)
        #expect(Semantic.bioPrivacy("follow https://example.com") != nil)
        #expect(Semantic.bioPrivacy("check www.mysite.io") != nil)
    }

    @Test func noPastRSVPs() {
        let now = Date()
        let past = Event(id: "e1", title: "Yesterday's Meeting", details: "", category: .chapterMeeting,
                         scope: .chapter, start: now.addingTimeInterval(-7200),
                         end: now.addingTimeInterval(-3600), location: nil,
                         latitude: nil, longitude: nil, chapterId: nil, competitiveEventName: nil)
        #expect(Semantic.rsvpTiming(event: past, now: now) != nil)
    }
}
