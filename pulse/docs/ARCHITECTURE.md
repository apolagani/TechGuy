# Pulse — Architecture

**Pattern:** Clean Architecture with the Repository Pattern, MVVM in the presentation layer via `@Observable` view-models, and feature-sliced directories. Domain logic is platform-agnostic Swift — it could back a watchOS or web client without rewriting business rules.

That sentence is the answer to "walk me through your architecture." This document is the proof.

---

## 1. The Layer Diagram

```mermaid
flowchart TB
    subgraph Presentation["PRESENTATION (SwiftUI + MVVM)"]
        V["Views<br/>FeedScreen · EventsScreen · CoachScreen …"]
        VM["ViewModels (@Observable, @MainActor)<br/>FeedViewModel · EventsViewModel · CoachViewModel …"]
        V --> VM
    end
    subgraph Domain["DOMAIN (pure Swift, no frameworks)"]
        E["Entities<br/>Member · Event · Announcement · Achievement"]
        UC["Use Cases / Engines<br/>EventLogic · StreakEngine · PitchScorer ·<br/>MentorMatcher · FuzzySearch · BusinessCardParser"]
        RP["Repository Protocols<br/>FeedRepository · EventRepository ·<br/>MemberRepository · ResourceRepository · ProximityProvider"]
    end
    subgraph Data["DATA"]
        RI["Repository Implementations<br/>MockFeedRepository … MockProximityProvider"]
        BE["MockBackend (actor)<br/>seeded world + latency + failure injection"]
        SD["SwiftData @Models<br/>user-owned state"]
        KC["Keychain<br/>session token"]
        SYS["System bridges<br/>EventKit · UserNotifications · Speech · Vision"]
        RI --> BE
    end
    VM --> UC
    VM --> RP
    VM --> SD
    RI -. conforms to .-> RP
    UC --> E
    SD -->|mappers| E
```

**The dependency rule:** arrows point inward only. Domain imports `Foundation` and nothing else — no SwiftUI, no SwiftData, no SceneKit. Presentation and Data both depend on Domain; they never depend on each other's concrete types. The compiler enforces this socially (single module) and the tests enforce it practically: every file in `PulseTests/` runs against Domain types with no UI imported.

## 2. Feature-Sliced Layout

```
Pulse/
  App/                      composition root: PulseApp, AppModel, AppSettings
  Features/
    Feed/        Domain/ · Presentation/
    Events/      Domain/ · Data/ (EventKit, notifications) · Presentation/
    Resources/   Domain/ (incl. FuzzySearch) · Presentation/
    Members/     Domain/ · Presentation/ (community, profile, settings)
    Achievements/ Domain/ (StreakEngine, badge catalog)
    Networking/  Domain/ (ProximityProvider) · Presentation/ (Radar)
    PitchCoach/  Domain/ (PitchScorer) · Data/ (RehearsalRecorder) · Presentation/
    Mentor/      Domain/ (MentorMatcher) · Presentation/
    Dashboard/   Domain/ (ChapterMetricsBuilder) · Presentation/
    Scanner/     Domain/ (BusinessCardParser) · Presentation/
    Onboarding/  Presentation/
  Shared/
    DesignSystem/   tokens, glass, motion, typography
    UI/             Atoms → Molecules → Organisms → Templates (atomic design)
    ThreeD/         SceneKit geometry factory + the three scenes
    Lib/            PRNG, haptics, formatters, Keychain, social links, a11y
  Data/             SeedFactory, MockBackend, repositories, SwiftData, DI
  Validation/       Syntactic.swift · Semantic.swift
```

A feature owns its aggregate (Events owns `Event`; Members owns `Member`). Cross-feature domain imports are allowed *within the domain layer only* — a deliberate "shared kernel" compromise documented here so judges hear it as a decision, not an accident.

## 3. MVVM, Concretely

Every screen pairs with one `@MainActor @Observable` view-model that owns state and side effects; views render state and forward intents. Example: `FeedViewModel.react(to:)` flips local state instantly (optimistic), then calls `FeedRepository.react`. On error it restores the previous state and surfaces a toast. The view contains zero business logic — it literally cannot reach the backend except through the view-model.

Dependency injection is constructor + environment based: `Repos` (the composition root's bundle of repository implementations) is built once in `AppModel` and handed down via SwiftUI's environment. Swapping `Repos.mock()` for `Repos.supabase()` is one line in one file — no view changes, which is exactly the point of the seam (see API_CONTRACT.md §4).

## 4. Concurrency Model

- `MockBackend` is an **actor**: the seeded world is mutable state behind serialized access, with simulated latency on every call so loading states are honest.
- View-models are `@MainActor`; repository calls hop off the main thread via async/await and land back for state writes.
- Streams: the radar consumes an `AsyncStream<[NearbyMember]>` — production BLE would publish into the identical stream type.
- Long work that must not block (Vision OCR) runs in `Task.detached` and returns values, never shared mutable state.

## 5. Data Handling & Storage (rubric line)

```mermaid
flowchart LR
    A["In-memory<br/>ViewModel state"] -->|"survives tab switches"| A
    B["SwiftData (on-device)<br/>profile · RSVPs · bookmarks · sessions ·<br/>achievements · streak · connections"] -->|"iOS Data Protection<br/>(file-level encryption)"| B
    C["Keychain<br/>session token"] -->|"hardware-backed,<br/>ThisDeviceOnly"| C
    D["MockBackend (actor)<br/>server-owned world"] -->|"latency + failure injection"| D
```

Rules we enforce: secrets never touch UserDefaults; PII lives in SwiftData under iOS file encryption with per-field privacy toggles governing *display*; mutations are optimistic-with-rollback; the streak cannot be set, only advanced through `StreakEngine` (unit-tested, including the clock-rollback case). Settings → Developer → "Simulate network failures" makes every third write fail so rollback is demonstrable on stage.

## 6. The 3D Subsystem

Three SceneKit scenes (onboarding diamond, trophy cabinet, networking radar) are built from **procedural geometry** — an icosahedron/octahedron/tetrahedron/gem vertex factory with flat-shaded normals for the cut-stone look, PBR materials at metalness 0.6 / roughness 0.2. There are zero model files in the bundle. Every scene has a functional 2D fallback (same data, same tap targets) engaged by Reduce Motion, the in-app reduce-effects toggle, or Low Power Mode — graceful degradation is part of the architecture, not an apology.

## 7. Error Handling Strategy

- Repository errors are domain-typed (`BackendError: LocalizedError`) and surface as toasts with human copy, announced to VoiceOver.
- Validation is two-layered by design (PRD §8): `Validate` answers "is it shaped right?", `Semantic` answers "does it make sense here?" — each returns a *specific* message, and the form field announces changes.
- Permission denials are product states, not failures: Pitch Coach offers the scripted rehearsal; the scanner offers photo OCR and a sample card; reminders show an inline enablement hint.

## 8. Testing Strategy

Unit tests target the decision-making code: validation (both layers), streak rules, conflict detection, the pitch scorer (including determinism), mentor matching (including explainability), fuzzy search, the card parser, and seed-world invariants (deterministic IDs, every chapter has officers, every post has a real author). UI behavior is exercised by hand against the seeded world — with a fixed seed, manual passes are reproducible. Next step if this went to production: snapshot tests on the atomic components and a UI-test pass over onboarding.

## 9. Why Native SwiftUI (the "why not cross-platform" answer)

The PRD originally sketched React Native; we pivoted to native SwiftUI during development (decision recorded 2026-06-10). What the pivot bought, concretely: the system Liquid Glass material instead of a blur imitation; on-device `SFSpeechRecognizer` so Pitch Coach transcription is real and private; VisionKit live OCR for the scanner; Swift Charts and SceneKit without bridging; and a **zero-third-party-dependency** build — no supply-chain surface, nothing to license, nothing to update the week of NLC (CITATIONS.md is one page because of this). The cost — single platform — is acceptable for an iOS-first competition demo, and the domain layer is the portable asset: porting means rewriting views, not rules.
