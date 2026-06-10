import Testing
import Foundation
@testable import Pulse

@Suite("Fuzzy search")
struct FuzzySearchTests {
    private let resources = [
        FBLAResource(id: "1", title: "Competitive Events Overview", summary: "Every event indexed",
                     kind: .link, category: .competitiveEvents,
                     url: URL(string: "https://www.fbla.org")!, tags: ["events", "guidelines"]),
        FBLAResource(id: "2", title: "Dress Code Visual Guide", summary: "Business professional illustrated",
                     kind: .document, category: .brandAssets,
                     url: URL(string: "https://www.fbla.org")!, tags: ["dress code"]),
        FBLAResource(id: "3", title: "Treasurer's Budget Workbook", summary: "Track dues and travel",
                     kind: .template, category: .officerToolkit,
                     url: URL(string: "https://www.fbla.org")!, tags: ["budget", "finance"]),
    ]

    @Test func exactSubstringWins() {
        let results = FuzzySearch.search("dress", in: resources)
        #expect(results.first?.id == "2")
    }

    @Test func tokenPrefixesMatch() {
        let results = FuzzySearch.search("comp event", in: resources)
        #expect(results.first?.id == "1")
    }

    @Test func subsequenceWithTyposStillFinds() {
        // "tresurer" — dropped letter, still an ordered subsequence.
        let results = FuzzySearch.search("tresurer", in: resources)
        #expect(results.contains { $0.id == "3" })
    }

    @Test func garbageMatchesNothing() {
        #expect(FuzzySearch.search("zzqxv", in: resources).isEmpty)
    }
}

@Suite("Business card parser")
struct BusinessCardParserTests {
    @Test func parsesTypicalCard() {
        let draft = BusinessCardParser.parse(lines: [
            "Jordan Velez",
            "Chapter President",
            "Bayline High School FBLA",
            "jordan.velez@students.bayline.k12.ca.us",
            "(702) 555-0188",
        ])
        #expect(draft.name == "Jordan Velez")
        #expect(draft.title == "Chapter President")
        #expect(draft.organization == "Bayline High School FBLA")
        #expect(draft.email == "jordan.velez@students.bayline.k12.ca.us")
        #expect(draft.phone?.contains("555") == true)
    }

    @Test func handlesShuffledLines() {
        let draft = BusinessCardParser.parse(lines: [
            "ana.r@school.edu",
            "Ana Reyes",
            "702.555.0142",
        ])
        #expect(draft.name == "Ana Reyes")
        #expect(draft.email == "ana.r@school.edu")
    }

    @Test func emptyInputYieldsEmptyDraft() {
        #expect(BusinessCardParser.parse(lines: []).isEmpty)
    }
}

@Suite("Seeded world")
struct SeedTests {
    @Test func deterministicAcrossBuilds() {
        let now = ISO8601DateFormatter().date(from: "2026-06-10T12:00:00Z")!
        let a = SeedFactory.build(now: now)
        let b = SeedFactory.build(now: now)
        #expect(a.members.map(\.id) == b.members.map(\.id))
        #expect(a.members.map(\.name) == b.members.map(\.name))
        #expect(a.events.map(\.id) == b.events.map(\.id))
        #expect(a.posts.map(\.id) == b.posts.map(\.id))
    }

    @Test func worldMeetsPRDScale() {
        let world = SeedFactory.build()
        #expect(world.members.count >= 200)
        #expect(world.chapters.count >= 12)
        #expect(world.events.count >= 50)
        #expect(world.posts.count >= 60)
        #expect(world.resources.count >= 20)
    }

    @Test func everyChapterHasOfficersToAuthorPosts() {
        let world = SeedFactory.build()
        for chapter in world.chapters where chapter.id != World.hqChapterId {
            let officers = world.members.filter { $0.chapterId == chapter.id && $0.role == .officer }
            #expect(!officers.isEmpty, "Chapter \(chapter.name) needs at least one officer")
        }
    }

    @Test func postsReferenceRealAuthors() {
        let world = SeedFactory.build()
        let memberIds = Set(world.members.map(\.id))
        for post in world.posts {
            #expect(memberIds.contains(post.authorId))
        }
    }
}
