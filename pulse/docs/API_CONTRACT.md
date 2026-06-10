# Pulse — API Contract

The contract between Pulse's presentation/domain layers and *any* backend. Today the implementation is `MockBackend` (an in-process actor with seeded data, simulated latency, and failure injection). The contract is the Swift repository protocols below — a production backend (REST or Supabase) implements the same surface and the rest of the app does not change. Section 5 maps every method to its future HTTP endpoint.

---

## 1. Conventions

- **Transport-agnostic:** all methods are `async throws`; callers treat every call as a network call (they already experience latency and failures from the mock).
- **Errors:** implementations throw `BackendError { message }` with human-readable, user-presentable copy. View-models surface it verbatim in a toast and roll back optimistic state. HTTP mapping: `400` validation → field-specific message; `401` → session refresh then retry once; `403/404` → explanatory toast; `5xx`/timeouts → "rolled back" toast.
- **Idempotency:** mutations are designed replay-safe — `react` takes a signed `delta`; `setPinned` takes the target state, not a toggle.
- **Pagination:** zero-based `page` with fixed server page size (12); an empty array is the end-of-feed signal.
- **Auth context:** `ViewerContext { memberId, chapterId, state, followedMemberIds }` rides along on feed reads. In production this collapses to the bearer token's claims; the mock takes it explicitly so filtering logic is identical and testable.

## 2. Read Surface

| Protocol.method | Returns | Notes |
|---|---|---|
| `FeedRepository.posts(filter:page:viewer:)` | `[Announcement]` | `filter ∈ all · myChapter · state · national · following`. Pinned posts ordered first on page 0 only. |
| `FeedRepository.post(id:)` | `Announcement?` | nil = deleted/unknown. |
| `FeedRepository.externalPosts(platform:)` | `[Announcement]` | Mirrored social content (X timeline, IG grid), `sourcePlatform` set. |
| `EventRepository.events()` | `[Event]` | Full window (-30d…+120d in the demo world); client derives month/agenda/next-up via `EventLogic`. |
| `EventRepository.event(id:)` | `Event?` | |
| `MemberRepository.members()` | `[Member]` | Directory, privacy flags included — *display* gating is client-side; production must also gate fields server-side (see §6). |
| `MemberRepository.member(id:)` / `chapter(id:)` | optional | |
| `MemberRepository.chapters()` | `[Chapter]` | Includes email-domain allowlists consumed by semantic validation. |
| `ResourceRepository.resources()` | `[FBLAResource]` | Library is small (≤ a few hundred); ships whole, searched client-side (`FuzzySearch`). |
| `ProximityProvider.updates()` | `AsyncStream<[NearbyMember]>` | Push-style stream; mock emits ~1Hz drifting positions. Production: CoreBluetooth scanner publishing into the same stream. |

## 3. Write Surface

| Protocol.method | Semantics | Optimistic UI |
|---|---|---|
| `FeedRepository.react(postId:delta:)` | `delta ∈ {+1, −1}`; server clamps ≥ 0 | count and heart flip instantly; rollback on throw |
| `FeedRepository.setPinned(postId:pinned:)` | officer-only (server must enforce); absolute state | pin flips, feed re-sorts after confirm |

User-owned writes (RSVPs, bookmarks, practice sessions, connections, profile, streak, achievements) intentionally do **not** cross this contract today — they persist in on-device SwiftData. Production sync would add a `SyncRepository` (push-on-change, last-write-wins for scalars, additive merge for sets) without touching feature code.

## 4. Sequence — Optimistic Reaction with Rollback

```mermaid
sequenceDiagram
    participant V as FeedScreen (View)
    participant VM as FeedViewModel
    participant R as FeedRepository
    participant B as Backend (actor / API)

    V->>VM: react(post)
    VM->>VM: count += 1, reacted ∪ {id}  (instant UI)
    VM->>R: react(postId, +1)
    R->>B: POST reaction
    alt success
        B-->>R: 200
        R-->>VM: return
    else failure (or injected failure)
        B-->>R: throw BackendError
        R-->>VM: rethrow
        VM->>VM: count −= 1, reacted ∖ {id}  (rollback)
        VM->>V: toast("Network dropped (simulated). Your change was rolled back.")
    end
```

Settings → Developer → *Simulate network failures* makes every third write throw, deterministically — the live demo of this diagram.

## 5. Production Endpoint Mapping

| Contract method | REST shape | Supabase shape |
|---|---|---|
| `posts(filter:page:viewer:)` | `GET /v1/feed?scope={filter}&page={n}` | `announcements` select + RLS view per scope |
| `post(id:)` | `GET /v1/posts/{id}` | `announcements?id=eq.{id}` |
| `externalPosts(platform:)` | `GET /v1/social/{platform}` | edge function caching the platform API |
| `react(postId:delta:)` | `POST /v1/posts/{id}/reactions {delta}` | RPC `react(post_id, delta)` |
| `setPinned(postId:pinned:)` | `PATCH /v1/posts/{id} {pinned}` | update w/ officer RLS policy |
| `events()` / `event(id:)` | `GET /v1/events[?id]` | `events` select |
| `members()` / `member(id:)` | `GET /v1/members[?id]` | `profiles` select through privacy view |
| `chapters()` / `chapter(id:)` | `GET /v1/chapters[?id]` | `chapters` select |
| `resources()` | `GET /v1/resources` | `resources` select |
| `updates()` (proximity) | n/a — device-local BLE | n/a |

Reference schema (mirrors the PRD's table sketch): `profiles`, `chapters`, `events`, `rsvps`, `announcements`, `achievements`, `connections`, `practice_sessions` — each with row-level security; profiles readable within chapter/state scope, PII columns gated by the owner's privacy flags.

## 6. Trust Boundary Notes

Client-side privacy gating (hiding email/grade/history per member flags) is a *courtesy* in the demo; the production server must enforce the same flags at query time — never ship fields the viewer isn't entitled to. Likewise officer checks on `setPinned` are asserted in the view-model for UX but must be authoritative server-side. The mock backend deliberately mirrors the *shape* of these rules so wiring the real enforcement is a policy change, not a redesign.

## 7. Versioning & Evolution

The contract lives in source (`Features/*/Domain/*Repository*.swift`) and changes by PR review. Additive evolution (new methods, optional fields) is non-breaking; breaking changes require a new protocol revision and a deprecation window. The seeded world's `SeedFactory.seed` is part of the demo contract too: changing it invalidates rehearsed demo scripts, so it's pinned and tested (`SeedTests.deterministicAcrossBuilds`).
