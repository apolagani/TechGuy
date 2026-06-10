import Foundation

/// Everything the "server" knows. Built once from a fixed seed: identical
/// data on every launch, every device, every judge demo. All people and
/// schools are fictional (see docs/CITATIONS.md); FAQ links point at real,
/// public FBLA help-center pages.
struct World: Sendable {
    var chapters: [Chapter]          // [0] is the demo user's chapter
    var members: [Member]
    var events: [Event]
    var posts: [Announcement]
    var externalPosts: [SocialPlatform: [Announcement]]
    var resources: [FBLAResource]

    static let hqChapterId = "ch-hq"
    static let nationalAccountId = "m-fbla-national"
}

enum SeedFactory {
    static let seed: UInt64 = 0x46_42_4C_41 // "FBLA"

    static func build(now: Date = .now) -> World {
        var rng = SplitMix64(seed: seed)
        let chapters = makeChapters()
        var members = makeMembers(chapters: chapters, rng: &rng, now: now)
        members.append(nationalAccount(now: now))
        let events = makeEvents(chapters: chapters, rng: &rng, now: now)
        let posts = makePosts(chapters: chapters, members: members, rng: &rng, now: now)
        let external = makeExternalPosts(rng: &rng, now: now)
        return World(
            chapters: chapters + [hqChapter()],
            members: members,
            events: events,
            posts: posts,
            externalPosts: external,
            resources: makeResources()
        )
    }

    // MARK: - Chapters

    private static func makeChapters() -> [Chapter] {
        // (name, school, state, domain) — all schools fictional.
        let rows: [(String, String, String, String)] = [
            ("Centennial Peaks FBLA", "Centennial Peaks High School", "NV", "centennialpeaks.k12.nv.us"),
            ("Red Rock Ridge FBLA", "Red Rock Ridge High School", "NV", "redrockridge.k12.nv.us"),
            ("Silver Mesa FBLA", "Silver Mesa Academy", "NV", "silvermesa.k12.nv.us"),
            ("Truckee Summit FBLA", "Truckee Summit High School", "NV", "truckeesummit.k12.nv.us"),
            ("Bayline FBLA", "Bayline High School", "CA", "bayline.k12.ca.us"),
            ("Sequoia Gate FBLA", "Sequoia Gate High School", "CA", "sequoiagate.k12.ca.us"),
            ("Hill Country FBLA", "Hill Country STEM Academy", "TX", "hillcountrystem.k12.tx.us"),
            ("Lone Star Prairie FBLA", "Lone Star Prairie High School", "TX", "lonestarprairie.k12.tx.us"),
            ("Peachtree Summit FBLA", "Peachtree Summit High School", "GA", "peachtreesummit.k12.ga.us"),
            ("Savannah Pines FBLA", "Savannah Pines High School", "GA", "savannahpines.k12.ga.us"),
            ("Lakefront FBLA", "Lakefront Preparatory School", "IL", "lakefrontprep.k12.il.us"),
            ("Prairie Light FBLA", "Prairie Light High School", "IL", "prairielight.k12.il.us"),
        ]
        return rows.enumerated().map { index, row in
            Chapter(
                id: "ch-\(index)",
                name: row.0,
                school: row.1,
                state: row.2,
                advisorEmail: "adviser@\(row.3)",
                emailDomains: [row.3, "students.\(row.3)"],
                socialHandles: [
                    .instagram: row.0.lowercased().replacingOccurrences(of: " ", with: ""),
                    .x: row.0.lowercased().replacingOccurrences(of: " ", with: "_"),
                    .linkedin: row.0.lowercased().replacingOccurrences(of: " ", with: "-"),
                    .tiktok: row.0.lowercased().replacingOccurrences(of: " ", with: ""),
                ]
            )
        }
    }

    private static func hqChapter() -> Chapter {
        Chapter(
            id: World.hqChapterId,
            name: "FBLA National",
            school: "FBLA National Center",
            state: "VA",
            advisorEmail: "info@fbla.org",
            emailDomains: ["fbla.org"],
            socialHandles: [.instagram: "fbla_national", .x: "FBLA_National", .linkedin: "fbla", .tiktok: "fbla_national"]
        )
    }

    private static func nationalAccount(now: Date) -> Member {
        Member(
            id: World.nationalAccountId,
            name: "FBLA National",
            pronouns: nil,
            chapterId: World.hqChapterId,
            state: "VA",
            grade: .senior,
            role: .officer,
            email: "social@fbla.org",
            skills: [],
            lookingFor: [],
            mentorInterest: .none,
            bio: "Official updates from the FBLA national office.",
            competitiveHistory: [],
            avatarSeed: 0xF1A6,
            privacy: PrivacySettings(showEmail: false, showGrade: false, showHistory: false, showSkills: false, discoverableOnRadar: false),
            joinedAt: now.addingTimeInterval(-86400 * 900)
        )
    }

    // MARK: - Members

    static let skillsPool = [
        "Finance", "Marketing", "Public Speaking", "Graphic Design", "Coding",
        "Data Analysis", "Entrepreneurship", "Hospitality", "Cybersecurity",
        "Economics", "Journalism", "Leadership",
    ]

    static let competitiveEventNames = [
        "Mobile Application Development", "Business Plan", "Public Speaking",
        "Job Interview", "Introduction to Programming", "Data Analysis",
        "Graphic Design", "Sales Presentation", "Impromptu Speaking",
        "Website Design", "Business Ethics", "Future Business Leader",
    ]

    private static let firstNames = [
        "Ava", "Liam", "Maya", "Noah", "Zoe", "Ethan", "Aisha", "Lucas", "Mia", "Mateo",
        "Priya", "Jaxon", "Lena", "Omar", "Ruby", "Kai", "Nora", "Diego", "Ivy", "Arjun",
        "Sofia", "Caleb", "Hana", "Marcus", "Elena", "Tyler", "Amara", "Felix", "Jade", "Andre",
        "Naomi", "Carter", "Leila", "Owen", "Tessa", "Ravi", "Chloe", "Dante", "Mei", "Julian",
        "Sana", "Blake", "Rosa", "Theo", "Anika", "Cole", "Yara", "Finn",
    ]
    private static let lastNames = [
        "Tran", "Okafor", "Ramirez", "Chen", "Patel", "Novak", "Kim", "Alvarez", "Singh", "Burke",
        "Nguyen", "Ortiz", "Mwangi", "Lopez", "Sato", "Klein", "Reddy", "Park", "Diaz", "Foster",
        "Haddad", "Ito", "Vargas", "Cohen", "Banks", "Cruz", "Ahmed", "Russo", "Mehta", "Wolfe",
        "Silva", "Chang", "Romero", "Khan", "Bauer", "Flores", "Yang", "Quinn", "Das", "Holt",
        "Marsh", "Rivera", "Kaur", "Stone", "Iqbal", "Boyd", "Nakamura", "Reyes",
    ]
    private static let bioTemplates = [
        "%@ at heart. Chasing a top-10 finish at NLC this year.",
        "Officer-track and obsessed with %@. Ask me about our chapter projects.",
        "First-generation FBLA member building skills in %@.",
        "%@ nerd, future founder. Always down to practice pitches.",
        "Balancing varsity season with %@ prep. It's going great. Mostly.",
    ]

    private static func makeMembers(chapters: [Chapter], rng: inout SplitMix64, now: Date) -> [Member] {
        var members: [Member] = []
        var usedNames = Set<String>()
        for index in 0..<200 {
            let chapter = chapters[index % chapters.count]
            var name = "\(rng.pick(firstNames)) \(rng.pick(lastNames))"
            while usedNames.contains(name) {
                name = "\(rng.pick(firstNames)) \(rng.pick(lastNames))"
            }
            usedNames.insert(name)

            let grade = rng.pick(GradeLevel.allCases)
            let skills = rng.pickMany(skillsPool, count: rng.int(in: 1...4))
            let historyCount = rng.int(in: 0...3)
            let history = (0..<historyCount).map { _ in
                CompetitiveRecord(
                    eventName: rng.pick(competitiveEventNames),
                    year: rng.int(in: 2024...2026),
                    level: rng.pick(["District", "State", "State", "National"]),
                    placement: rng.bool(probability: 0.45) ? rng.int(in: 1...10) : nil
                )
            }
            let mentorInterest: MentorInterest =
                grade == .senior || grade == .junior
                    ? rng.pick([.mentor, .mentor, .both, .none])
                    : rng.pick([.mentee, .mentee, .both, .none])
            let handle = name.lowercased().replacingOccurrences(of: " ", with: ".")

            members.append(
                Member(
                    id: "m-\(index)",
                    name: name,
                    pronouns: rng.bool(probability: 0.6) ? rng.pick(["she/her", "he/him", "they/them"]) : nil,
                    chapterId: chapter.id,
                    state: chapter.state,
                    grade: grade,
                    // Indices cycle through chapters, so the first 3 cycles
                    // guarantee every chapter at least 3 officers.
                    role: (index < chapters.count * 3 || rng.bool(probability: 0.05)) ? .officer : .member,
                    email: "\(handle)@students.\(chapter.emailDomains[0])",
                    skills: skills,
                    lookingFor: rng.pickMany(LookingFor.allCases, count: rng.int(in: 0...2)),
                    mentorInterest: mentorInterest,
                    bio: String(format: rng.pick(bioTemplates), skills.first ?? "business"),
                    competitiveHistory: history,
                    avatarSeed: rng.next(),
                    privacy: PrivacySettings(
                        showEmail: false,
                        showGrade: true,
                        showHistory: rng.bool(probability: 0.9),
                        showSkills: true,
                        discoverableOnRadar: rng.bool(probability: 0.85)
                    ),
                    joinedAt: now.addingTimeInterval(-Double(rng.int(in: 30...700)) * 86400)
                )
            )
        }
        return members
    }

    // MARK: - Events

    private static func makeEvents(chapters: [Chapter], rng: inout SplitMix64, now: Date) -> [Event] {
        var events: [Event] = []
        let cal = Calendar.current

        func date(daysFromNow: Int, hour: Int, minute: Int = 0) -> Date {
            let day = cal.date(byAdding: .day, value: daysFromNow, to: cal.startOfDay(for: now))!
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }

        // Anchor events every member recognizes.
        events.append(Event(
            id: "ev-nlc",
            title: "National Leadership Conference",
            details: "The big one. Competitive event finals, leadership workshops, and the national awards session. Pulse was built for this week.",
            category: .conference, scope: .national,
            start: date(daysFromNow: 19, hour: 8), end: date(daysFromNow: 23, hour: 21),
            location: "Anaheim Convention Center", latitude: 33.8003, longitude: -117.9190,
            chapterId: nil, competitiveEventName: nil
        ))
        events.append(Event(
            id: "ev-mad-prelim",
            title: "Mobile App Development · Preliminary Round",
            details: "7-minute presentation + 3-minute Q&A in the open presentation hall. Three devices max, no projector, bring an offline build.",
            category: .competition, scope: .national,
            start: date(daysFromNow: 20, hour: 9, minute: 30), end: date(daysFromNow: 20, hour: 9, minute: 43),
            location: "Anaheim Convention Center · Hall C", latitude: 33.8003, longitude: -117.9190,
            chapterId: nil, competitiveEventName: "Mobile Application Development"
        ))
        events.append(Event(
            id: "ev-dues",
            title: "National Dues Deadline",
            details: "National membership dues must be received by 11:59 PM ET. No dues, no NLC eligibility.",
            category: .deadline, scope: .national,
            start: date(daysFromNow: 9, hour: 20, minute: 59), end: date(daysFromNow: 9, hour: 21),
            location: nil, latitude: nil, longitude: nil,
            chapterId: nil, competitiveEventName: nil
        ))

        let meetingTopics = [
            "Officer elections planning", "NLC travel logistics", "Fundraiser retro + next steps",
            "Competitive event sign-ups", "Guest speaker: local founder", "Community service day prep",
            "March of Dimes drive kickoff", "Chapter social night",
        ]
        let webinarTopics = [
            "Crushing the Q&A round", "Personal finance for students", "Resume clinic with state officers",
            "Intro to case competitions", "Social media for chapters",
        ]

        var counter = 0
        for chapter in chapters {
            for _ in 0..<3 {
                counter += 1
                let day = rng.int(in: -20...75)
                let hour = rng.int(in: 7...18)
                events.append(Event(
                    id: "ev-\(counter)",
                    title: rng.pick(meetingTopics),
                    details: "Hosted by \(chapter.name). Agenda posted in the feed — bring your laptop and one idea.",
                    category: .chapterMeeting, scope: .chapter,
                    start: date(daysFromNow: day, hour: hour),
                    end: date(daysFromNow: day, hour: hour + 1),
                    location: "\(chapter.school) · Room \(100 + rng.int(in: 1...40))",
                    latitude: nil, longitude: nil,
                    chapterId: chapter.id, competitiveEventName: nil
                ))
            }
        }
        for state in ["NV", "CA", "TX", "GA", "IL"] {
            counter += 1
            let day = rng.int(in: 5...45)
            events.append(Event(
                id: "ev-\(counter)",
                title: "\(state) State Officer Workshop",
                details: "Statewide training day: chapter operations, membership growth, and competition strategy.",
                category: .conference, scope: .state,
                start: date(daysFromNow: day, hour: 9), end: date(daysFromNow: day, hour: 15),
                location: "\(state) State Conference Center",
                latitude: nil, longitude: nil, chapterId: nil, competitiveEventName: nil
            ))
        }
        for _ in 0..<8 {
            counter += 1
            let day = rng.int(in: -10...60)
            let name = rng.pick(competitiveEventNames)
            events.append(Event(
                id: "ev-\(counter)",
                title: "\(name) · Practice Round",
                details: "Mock judging with alumni volunteers. Full rating-sheet scoring and written feedback.",
                category: .competition, scope: .state,
                start: date(daysFromNow: day, hour: 16), end: date(daysFromNow: day, hour: 18),
                location: "Virtual + regional sites", latitude: nil, longitude: nil,
                chapterId: nil, competitiveEventName: name
            ))
        }
        for topic in webinarTopics {
            counter += 1
            let day = rng.int(in: 1...50)
            events.append(Event(
                id: "ev-\(counter)",
                title: topic,
                details: "Live national webinar with Q&A. Recording posted to the Resource Library afterward.",
                category: .webinar, scope: .national,
                start: date(daysFromNow: day, hour: 17), end: date(daysFromNow: day, hour: 18),
                location: "Online", latitude: nil, longitude: nil,
                chapterId: nil, competitiveEventName: nil
            ))
        }
        for (offset, title) in ["State registration closes", "Hotel block reservation deadline", "Competitive event submission window"].enumerated() {
            counter += 1
            events.append(Event(
                id: "ev-\(counter)",
                title: title,
                details: "Calendar reminder recommended — these do not move.",
                category: .deadline, scope: .state,
                start: date(daysFromNow: 6 + offset * 11, hour: 21, minute: 59),
                end: date(daysFromNow: 6 + offset * 11, hour: 22),
                location: nil, latitude: nil, longitude: nil,
                chapterId: nil, competitiveEventName: nil
            ))
        }
        return events
    }

    // MARK: - Feed posts

    private static func makePosts(chapters: [Chapter], members: [Member], rng: inout SplitMix64, now: Date) -> [Announcement] {
        var posts: [Announcement] = []
        let officersByChapter = Dictionary(grouping: members.filter { $0.role == .officer }, by: \.chapterId)

        let announcementBodies = [
            "Reminder: dues hit the national deadline next week. If your name isn't on the roster, you can't compete — two-minute fix, do it today.",
            "Huge congrats to everyone who advanced from districts! Check the events tab for your prelim time slots and start booking practice runs.",
            "We need 6 volunteers for Saturday's community service day. RSVP in the events tab — service hours count toward the chapter award.",
            "Officer applications open Friday. If you've been waiting for a sign to step up, this is it.",
            "T-shirt orders close Sunday night. Wear the chapter colors at state or be the one person in gray. Your call.",
            "Fundraiser totals are in: we cleared our NLC travel goal by 12%. Every competitor who needed support is covered.",
        ]
        let articleRows: [(String, String, String)] = [
            ("How our chapter doubled membership in one semester",
             "We stopped pitching FBLA as a club and started pitching it as a launchpad. Here's the playbook: a first-meeting demo day, competitive-event speed matching, and pairing every new member with a returning one for their first 30 days. Retention followed the relationships, not the pizza budget.",
             "TL;DR: Demo-day recruiting + 30-day buddy pairings doubled membership; relationships beat pizza."),
            ("What judges actually score in presentation events",
             "We interviewed three veteran judges after last season. The pattern: they score the rating sheet top to bottom while you talk, so signpost it for them. Name your architecture. Show the planning docs. Answer Q&A with the rubric's vocabulary. Polish matters, but mapping to the sheet is what moves placements.",
             "TL;DR: Judges follow the rating sheet literally — structure your presentation in its order and vocabulary."),
            ("A freshman's guide to your first competitive event",
             "Pick one event before winter break. Read its guidelines twice. Build something small but finished — judges reward complete over ambitious. Then rehearse out loud, on a timer, more times than feels reasonable. Nerves shrink with reps, not with talent.",
             "TL;DR: Choose early, finish small, rehearse on a timer. Complete beats ambitious."),
        ]
        let photoCaptions = [
            "District qualifier day. Six advancing to state!",
            "Chapter social night — bowling scores classified.",
            "Service Saturday: 240 meals packed in two hours.",
            "State send-off for our 14 competitors!",
        ]

        var counter = 0
        for chapter in chapters {
            let officers = officersByChapter[chapter.id] ?? []
            guard !officers.isEmpty else { continue }
            let postCount = 5 + rng.int(in: 0...2)
            for slot in 0..<postCount {
                counter += 1
                let author = rng.pick(officers)
                let ageHours = Double(rng.int(in: 2...480))
                let createdAt = now.addingTimeInterval(-ageHours * 3600)
                let chapterMembers = members.filter { $0.chapterId == chapter.id }
                let comments = (0..<rng.int(in: 0...4)).map { c -> Comment in
                    Comment(
                        id: "cm-\(counter)-\(c)",
                        authorId: rng.pick(chapterMembers).id,
                        text: rng.pick([
                            "Let's go!!", "Signed up 🙌", "Can we get the slides after?",
                            "Proud of this chapter.", "Who's carpooling?", "Needed this reminder, thanks.",
                        ]),
                        createdAt: createdAt.addingTimeInterval(Double(rng.int(in: 600...7200)))
                    )
                }
                let roll = rng.double01()
                if roll < 0.55 {
                    posts.append(Announcement(
                        id: "p-\(counter)", kind: .announcement, authorId: author.id,
                        chapterId: chapter.id, scope: .chapter,
                        title: nil, body: rng.pick(announcementBodies), tldr: nil, photoSeeds: [],
                        createdAt: createdAt, pinned: slot == 0 && rng.bool(probability: 0.5),
                        reactionCount: rng.int(in: 2...60), comments: comments, sourcePlatform: nil
                    ))
                } else if roll < 0.8 {
                    let article = rng.pick(articleRows)
                    posts.append(Announcement(
                        id: "p-\(counter)", kind: .article, authorId: author.id,
                        chapterId: chapter.id, scope: rng.bool(probability: 0.3) ? .state : .chapter,
                        title: article.0, body: article.1, tldr: article.2, photoSeeds: [],
                        createdAt: createdAt, pinned: false,
                        reactionCount: rng.int(in: 5...90), comments: comments, sourcePlatform: nil
                    ))
                } else {
                    posts.append(Announcement(
                        id: "p-\(counter)", kind: .photos, authorId: author.id,
                        chapterId: chapter.id, scope: .chapter,
                        title: nil, body: rng.pick(photoCaptions),
                        tldr: nil, photoSeeds: (0..<rng.int(in: 3...5)).map { _ in rng.next() },
                        createdAt: createdAt, pinned: false,
                        reactionCount: rng.int(in: 8...80), comments: comments, sourcePlatform: nil
                    ))
                }
            }
        }

        let nationalBodies = [
            "Registration for the National Leadership Conference is officially open. Lock housing early — the official block fills fast.",
            "New this year: every competitive event's rating sheet is posted in the Resource Library. Build to the sheet.",
            "Congratulations to our newest Business Achievement Award earners — 4,000 members leveled up this quarter.",
            "Chapter advisers: the spring compliance checklist ships Friday. One form, ten minutes, zero surprises at NLC.",
        ]
        for (index, body) in nationalBodies.enumerated() {
            counter += 1
            posts.append(Announcement(
                id: "p-\(counter)", kind: .announcement, authorId: World.nationalAccountId,
                chapterId: nil, scope: .national,
                title: nil, body: body, tldr: nil, photoSeeds: [],
                createdAt: now.addingTimeInterval(-Double(index * 26 + 4) * 3600),
                pinned: index == 0, reactionCount: 120 + index * 37,
                comments: [], sourcePlatform: nil
            ))
        }
        return posts.sorted { $0.createdAt > $1.createdAt }
    }

    private static func makeExternalPosts(rng: inout SplitMix64, now: Date) -> [SocialPlatform: [Announcement]] {
        let xBodies = [
            "NLC competitor numbers are live in the portal. Screenshot yours and tag your chapter. 🏆",
            "Reminder: prelim rooms have no projectors — rehearse the tabletop setup. Your future self says thanks.",
            "250,000 members. One stage. See you at nationals.",
            "Dress code check: business professional for all competitive events. The five-point penalty is real.",
            "Shoutout to every adviser staying late for practice rounds this month. You are the engine. 💙",
            "Pro tip from past national champs: rehearse your Q&A twice as much as your presentation.",
        ]
        var x: [Announcement] = []
        for (index, body) in xBodies.enumerated() {
            x.append(Announcement(
                id: "x-\(index)", kind: .announcement, authorId: World.nationalAccountId,
                chapterId: nil, scope: .national, title: nil, body: body, tldr: nil, photoSeeds: [],
                createdAt: now.addingTimeInterval(-Double(index * 9 + 2) * 3600),
                pinned: false, reactionCount: 200 + index * 83, comments: [], sourcePlatform: .x
            ))
        }
        var rngCopy = rng
        let instagram = (0..<6).map { index -> Announcement in
            Announcement(
                id: "ig-\(index)", kind: .photos, authorId: World.nationalAccountId,
                chapterId: nil, scope: .national, title: nil,
                body: "Chapter spotlight #\(index + 1)", tldr: nil,
                photoSeeds: [rngCopy.next()],
                createdAt: now.addingTimeInterval(-Double(index) * 86400),
                pinned: false, reactionCount: 500 + index * 120, comments: [], sourcePlatform: .instagram
            )
        }
        return [.x: x, .instagram: instagram]
    }

    // MARK: - Resources

    private static func makeResources() -> [FBLAResource] {
        func r(_ id: Int, _ title: String, _ summary: String, _ kind: ResourceKind,
               _ category: ResourceCategory, _ url: String, _ tags: [String]) -> FBLAResource {
            FBLAResource(id: "rs-\(id)", title: title, summary: summary, kind: kind,
                         category: category, url: URL(string: url)!, tags: tags)
        }
        return [
            // Competitive events
            r(1, "Competitive Events Overview", "Every high school event, its type, and its guidelines in one index.", .link, .competitiveEvents, "https://www.fbla.org/divisions/fbla/fbla-competitive-events/", ["events", "guidelines", "index"]),
            r(2, "Mobile App Development Guidelines", "Official 2025–26 event guidelines: topic, timing, devices, and the full rating sheet.", .document, .competitiveEvents, "https://www.fbla.org/divisions/fbla/fbla-competitive-events/", ["mobile app", "rating sheet", "MAD"]),
            r(3, "Competitive Events Policy & Procedures Manual", "The rules above the rules — eligibility, penalties, and protests.", .document, .competitiveEvents, "https://fbla.zendesk.com/hc/en-us/articles/28638880533652-Competitive-Events-Policy-Procedures-Manual", ["policy", "procedures", "eligibility"]),
            r(4, "Honor Code", "What original work means in FBLA competition, and what happens when it isn't.", .document, .competitiveEvents, "https://fbla.zendesk.com/hc/en-us/articles/5752382595092-Competitive-Events-Honor-Code", ["honor code", "integrity"]),
            r(5, "Presentation Skills Crash Course", "A 40-minute video course on stage presence for judged events.", .video, .competitiveEvents, "https://www.youtube.com/@FBLA_National", ["presentation", "video", "delivery"]),
            r(6, "Rating Sheet Self-Score Template", "Score your own run-through like a judge before a judge does.", .template, .competitiveEvents, "https://www.fbla.org/divisions/fbla/fbla-competitive-events/", ["rating sheet", "practice", "template"]),
            // Officer toolkit
            r(10, "Chapter Meeting Agenda Template", "A tight 45-minute agenda format that keeps meetings moving.", .template, .officerToolkit, "https://www.fbla.org/", ["agenda", "meetings", "template"]),
            r(11, "Membership Recruitment Playbook", "Scripts, posters, and a first-meeting plan for recruiting season.", .document, .officerToolkit, "https://www.fbla.org/", ["recruitment", "membership"]),
            r(12, "Officer Transition Checklist", "Hand off accounts, files, and traditions without dropping anything.", .template, .officerToolkit, "https://www.fbla.org/", ["transition", "officers", "checklist"]),
            r(13, "Running Elections the Fair Way", "Nomination windows, speeches, and ballots — a complete elections kit.", .document, .officerToolkit, "https://www.fbla.org/", ["elections", "governance"]),
            r(14, "Treasurer's Budget Workbook", "Track dues, fundraisers, and travel budgets in one workbook.", .template, .officerToolkit, "https://www.fbla.org/", ["budget", "treasurer", "finance"]),
            // Brand assets
            r(20, "FBLA Brand Center", "Official logos, colors, and usage rules for chapter materials.", .link, .brandAssets, "https://www.fbla.org/", ["brand", "logo", "colors"]),
            r(21, "Chapter Social Media Kit", "Post templates sized for Instagram, X, and TikTok in brand colors.", .template, .brandAssets, "https://www.fbla.org/", ["social", "templates", "instagram"]),
            r(22, "Dress Code Visual Guide", "Business professional vs. business casual, illustrated.", .document, .brandAssets, "https://fbla.zendesk.com/hc/en-us/articles/5751910025876-Dress-Code", ["dress code", "professional"]),
            // Programs of work
            r(30, "Business Achievement Awards Guide", "The four BAA levels and how members earn each one.", .document, .programsOfWork, "https://www.fbla.org/", ["BAA", "awards", "program"]),
            r(31, "Community Service Project Ideas", "Twenty service projects chapters actually finished, with hour estimates.", .document, .programsOfWork, "https://www.fbla.org/", ["service", "projects", "community"]),
            r(32, "March of Dimes Partnership Kit", "FBLA's national service partner — campaign kit and fundraising trackers.", .link, .programsOfWork, "https://www.fbla.org/", ["march of dimes", "service", "fundraising"]),
            // FAQ
            r(40, "Do I have to show photo ID to compete?", "Yes — what counts as valid ID at check-in.", .link, .faq, "https://fbla.zendesk.com/hc/en-us/articles/5751994183572-Do-I-have-to-show-photo-ID-to-compete", ["ID", "check-in", "faq"]),
            r(41, "Code of Conduct", "Expectations for every attendee at FBLA conferences.", .link, .faq, "https://www.fbla.org/codeofconduct/", ["conduct", "rules"]),
            r(42, "When are national dues due?", "March 1, 11:59 PM Eastern — and why it can't slide.", .link, .faq, "https://www.fbla.org/", ["dues", "deadline", "membership"]),
            r(43, "How do NLC prelims and finals work?", "Sections, advancement math, and what judges see in each round.", .link, .faq, "https://www.fbla.org/divisions/fbla/fbla-competitive-events/", ["NLC", "finals", "advancement"]),
        ]
    }
}
