# Pulse — FBLA Member Engagement App

**FBLA Mobile Application Development 2025–26 · Topic: "Design the Future of Member Engagement"**

Pulse is a concept for the official FBLA member app: a feed-driven, Liquid-Glass, fully native SwiftUI iOS app where profiles, the event calendar, the resource library, chapter news, and social channels live in one place — plus six features no other entry will have (on-device Pitch Coach, Networking Radar, 3D trophy cabinet & streaks, Mentor Match, Chapter Pulse analytics, business-card scanner).

**Zero third-party dependencies.** Every capability is a first-party Apple framework (see `docs/CITATIONS.md`).

---

## Run It

Requirements: **Xcode 16 or newer** (Xcode 26+ recommended — see note below), iOS 17+ device or simulator.

```bash
open pulse/Pulse.xcodeproj
```

1. Select the **Pulse** scheme and an iPhone simulator (or your device).
2. First run on a device: Signing & Capabilities → set your personal team (bundle id `com.anirudhpolagani.pulse` — change freely).
3. ⌘R. Onboarding's **"Explore as demo member"** button drops you into a fully populated app in one tap.

Run the unit tests with ⌘U (validation, streaks, conflict detection, pitch scorer, mentor matcher, fuzzy search, card parser, seed determinism).

### Xcode / iOS version notes

- **Minimum deployment target: iOS 17.** Everything works there; the design renders the layered glass recipe.
- **Built with the iOS 26 SDK (Xcode 26+):** glass surfaces automatically upgrade to the system **Liquid Glass** material. This is gated twice (`#if swift(>=6.2)` + `#available(iOS 26)`) in one file — `Pulse/Shared/DesignSystem/Glass.swift` — so older Xcode versions compile the fallback cleanly.
- This project was authored in a Linux cloud environment where SwiftUI cannot be compiled, so expect the possibility of small first-build fixes in Xcode. Two safety nets are included:
  - The Xcode project uses **synchronized folders** (Xcode 16 format) — new/changed source files are picked up automatically, no pbxproj surgery.
  - If the project file ever misbehaves: `brew install xcodegen && cd pulse && xcodegen generate` regenerates it from `project.yml`.

### Demo-day switches (Settings tab inside the app)

| Switch | What it does |
|---|---|
| Simulate network failures | Every 3rd write fails → live demo of optimistic-update rollback |
| Reduce effects | Forces 2D fallbacks for all 3D scenes + disables tilt specular |
| Reset demo data | Wipes device state, returns to onboarding (seeded world untouched) |

Permission-free demo paths exist for every gated feature: Pitch Coach → "Run demo rehearsal", Scanner → "Sample card", Radar → simulated proximity feed (labeled as such).

## Where Things Are

```
pulse/
  Pulse.xcodeproj          ← open this
  Pulse/                   ← app source (feature-sliced; see docs/ARCHITECTURE.md)
    App/                   composition root (PulseApp, AppModel, settings)
    Features/<Feature>/    Domain / Data / Presentation per feature
    Shared/                design system · atomic UI kit · 3D · utilities
    Data/                  seeded world, mock backend, SwiftData, DI
    Validation/            syntactic + semantic validators
  PulseTests/              unit tests (Swift Testing)
  docs/                    the 8-document judges' packet (start at PLANNING.md)
  scripts/                 app-icon generator (node, zero deps)
  project.yml              XcodeGen fallback for the project file
```

## The Judges' Packet (`/docs`)

| Doc | Rating-sheet line it serves |
|---|---|
| `PLANNING.md` | Planning process, tangible documents |
| `ARCHITECTURE.md` | Classes/modules/components · architectural patterns |
| `USER_JOURNEY.md` | UX design: user journey |
| `DESIGN_RATIONALE.md` | UX design rationale · icons/graphics |
| `API_CONTRACT.md` | Data handling · documentation |
| `ACCESSIBILITY_AUDIT.md` | Accessibility features, ease of use |
| `CITATIONS.md` | Copyright compliance, library documentation |
| this `README.md` | Read-me requirement, run instructions |

## Honest Status

- ✅ All five required prompt features implemented and interactive; all six innovation features interactive.
- ✅ Real on-device tech where it counts: Speech transcription, Vision OCR, EventKit, local notifications, Keychain, SwiftData, SceneKit, Swift Charts.
- 🟡 Deliberately mocked (and labeled in-app): backend (seeded actor behind repository protocols), Bluetooth proximity, Instagram/X embedded content, "offline download" of resources (flag-only).
- 🟡 Authored without a macOS compiler in the loop — first build happens on your Mac; the unit-test suite is the fastest smoke signal.
- ⬜ Before NLC: complete the Development Tools disclosure checklist in `docs/CITATIONS.md` §7 and re-run the accessibility script in `docs/ACCESSIBILITY_AUDIT.md` §5 on the demo device.
