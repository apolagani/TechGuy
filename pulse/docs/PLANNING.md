# Pulse — Planning Document

**Event:** FBLA Mobile Application Development, 2025–26
**Topic:** *Design the Future of Member Engagement* — a concept for the official FBLA member app
**Team:** Nevada FBLA · Codename **Pulse**

> This is the tangible planning artifact the rating sheet asks for ("Explains process using industry terminology and displays tangible planning documents"). Print it. Hand it to judges. The other seven documents in `/docs` go deeper on each discipline.

---

## 1. Problem Statement

FBLA is a 250,000-member organization whose member experience is fragmented across at least eight surfaces: the national website, a members-only portal, chapter group chats, school announcements, state newsletters, individual social media accounts, paper handouts, and adviser email. The cost of that fragmentation is concrete:

1. **Members miss deadlines.** Dues, registration windows, and submission deadlines live in different places with different formats. A missed March 1 dues payment ends a competitive season before it starts.
2. **Chapters operate in silos.** A chapter in Reno has no ambient awareness of what a chapter in Atlanta is doing — no shared feed, no discovery.
3. **New members don't know how to start.** The on-ramp from "joined the club" to "registered competitor" is tribal knowledge.
4. **Officers do manual distribution.** A single announcement is re-typed into five channels by hand.
5. **There is no single source of truth for resources.** Guidelines, rating sheets, and toolkits are scattered PDFs.

Pulse's thesis: **one feed-driven app, with the calendar, library, directory, and social channels attached to it,** turns engagement from a scavenger hunt into a habit.

## 2. Research Synthesis

*Method note: the personas and findings below are an illustrative synthesis built from our own chapter experience and public FBLA materials (guidelines, help-center articles, conference schedules). They are planning inputs, not a formal study — and the demo data in the app is entirely fictional.*

What we kept hearing from members in our chapter and district:

- "I found out about the practice round *after* it happened."
- "I didn't know anyone at conference except the four people from my school."
- "I rehearsed my presentation alone in my room with a phone timer."
- Officers: "I post the same thing in five apps and still get asked where it is."

Three insights drove scope:

- **Insight A — deadlines are the retention moment.** A member who misses an eligibility deadline disengages for the year. → calendar with *smart reminders* and *conflict detection* is a required feature, not a nice-to-have.
- **Insight B — engagement is social, not informational.** Members open apps where people are. → feed first, with reactions, comments, and officer pins; the directory, radar, and mentor match make the network visible.
- **Insight C — competition prep is the hardest unmet need.** There is no tooling between "read the guidelines" and "perform for judges." → Pitch Coach: scored, private, on-device rehearsal.

## 3. Personas

| Persona | Snapshot | Top jobs-to-be-done |
|---|---|---|
| **Riley, 9th grade, first-year member** | Joined because a friend did. Curious, intimidated. | Understand what FBLA offers; pick a first event; not miss the dues deadline. |
| **Maya, 11th grade, competitor** | State qualifier in Mobile App Development. | Track every competition date; rehearse with feedback; find a mentor who's been to NLC. |
| **Dev, 12th grade, chapter president** | Runs a 60-member chapter with two co-officers. | Push announcements once; see if the chapter is healthy; fill event volunteer slots. |
| **Ms. Alvarez, adviser (secondary)** | Oversees compliance and travel. | Members self-serve answers; fewer "where is the form" emails. |

## 4. Solution Map (Prompt → Feature)

The 2025–26 prompt requires five capabilities. Every one ships, and onboarding's tour screen narrates this correlation to the user (and the judges):

```mermaid
flowchart LR
    subgraph Prompt["FBLA 2025–26 Prompt"]
        P1[Member profiles]
        P2[Calendar & reminders]
        P3[Key resources & documents]
        P4[News feed]
        P5[Social media integration]
    end
    subgraph Pulse["Pulse Features"]
        F1["Profile + privacy controls + QR card"]
        F2["Events: month/agenda, smart reminders,<br/>conflict detection, EventKit export"]
        F3["Resource Library: fuzzy search,<br/>bookmarks, frequency learning"]
        F4["Feed: chapter/state/national scopes,<br/>officer pins, TL;DR summaries"]
        F5["IG · X · LinkedIn · TikTok deep links,<br/>embedded chapter grid, share sheet"]
    end
    P1 --> F1
    P2 --> F2
    P3 --> F3
    P4 --> F4
    P5 --> F5
```

Beyond the required five, six differentiators target the *Innovation & Creativity* line: Pitch Coach (on-device scored rehearsal), Networking Radar (proximity discovery, mocked per scope), Streaks & 3D trophy cabinet, Mentor Match (explainable algorithm), Chapter Pulse (officer analytics), and the AR-style business card scanner (live Vision OCR).

## 5. Success Metrics (Concept KPIs)

If FBLA shipped Pulse nationally, we would instrument:

- **Activation:** % of new members completing onboarding in < 90 seconds (app target: every test run under 90s).
- **Deadline save rate:** reminders delivered ÷ deadline events RSVP'd.
- **Weekly active members per chapter** (the Chapter Pulse headline number).
- **Rehearsal depth:** median Pitch Coach sessions per registered competitor (target ≥ 3 before conference).
- **Cross-chapter connections** created per conference day.

## 6. Scope Decisions

| Decision | Choice | Why |
|---|---|---|
| Platform | **Native iOS, SwiftUI** | Smartphone-deployable per guidelines; native Liquid Glass materials, Speech, Vision, Charts, SceneKit with zero third-party dependencies (see ARCHITECTURE.md and CITATIONS.md). |
| Backend | **Seeded in-process mock behind repository protocols** | Judges' venues have unreliable wifi; the rubric scores the app, not our server bill. The repository seam makes a real backend a data-layer swap (API_CONTRACT.md). |
| Bluetooth proximity | **Mocked provider** | Real BLE at a conference is out of demo scope; the `ProximityProvider` protocol is the production seam. |
| AI feedback | **Deterministic on-device scorer** | Reproducible demos, zero privacy exposure, no network dependency. |
| Imagery | **100% generated in code** | No licensing risk, fully offline, instant loads. |

## 7. Build Plan & Milestones

Architecture-first order (mirrors the repo history): tokens & design system → atomic component library → domain entities + use cases → seeded data layer → feature screens in rubric order (profiles, calendar, resources, feed, social) → innovation features → accessibility pass → docs.

## 8. Risks & Mitigations

- **Venue connectivity fails** → app is fully offline by design; demo build needs no network.
- **3D performance on older devices** → every scene has a 2D fallback, auto-engaged by Reduce Motion, Low Power Mode, or the in-app "reduce effects" switch.
- **Permission denial mid-demo** → Pitch Coach and Scanner both have no-permission demo paths (scripted rehearsal, sample card).
- **Demo data drift between run-throughs** → world generation is seeded; Settings → Reset returns to a known state.
