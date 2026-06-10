# Pulse — User Journeys

Three journeys cover the personas from PLANNING.md: the first-run journey (Riley, new member), the daily journey (Maya, competitor), and the officer journey (Dev, chapter president). Each maps the steps, the screens, the emotional beat we designed for, and the rubric line it serves. UX rationale for *why* screens look and move the way they do lives in DESIGN_RATIONALE.md.

---

## 1. First-Run Journey — "from download to belonging in 90 seconds"

Target: a brand-new member completes onboarding without confusion in under 90 seconds (Definition of Done #8).

```mermaid
journey
    title Riley's first run
    section Launch
      3D diamond splash, one tagline: 5: Riley
      Tap "Get started" (diamond bursts): 5: Riley
    section Identity
      Pick role (member/officer) + mentorship stance: 4: Riley
      Profile form with live validation: 4: Riley
    section Orientation
      Five-card tour mapping the app to FBLA's five jobs: 5: Riley
      Permissions primer (nothing requested yet): 5: Riley
    section Arrival
      Lands on Feed; "Founding Pulse" badge celebration: 5: Riley
```

Design decisions on this path:

- **The splash earns its seconds.** One 3D moment, one sentence, two buttons. The second button — *Explore as demo member* — exists for judges and advisers: a pre-validated identity in one tap.
- **Validation teaches instead of scolding.** The email field runs syntactic *then* semantic checks; typing a school email auto-selects the matching chapter (the same domain→chapter rule that, in reverse, blocks a mismatched chapter at submit). Error copy says what to do next, never just "invalid."
- **Permissions are explained before they're ever requested.** The primer lists mic/speech, write-only calendar, camera, and notifications with the moment each will be asked. First impressions of a system dialog should never be a surprise (and the App-Store-review answer is the same answer).
- **The first badge fires immediately.** Completing onboarding awards *Founding Pulse* with the full celebration — particles, weighty haptic — so the reward loop is taught in the first minute.

## 2. Daily Member Journey — "Maya checks Pulse with breakfast"

```mermaid
flowchart TD
    A["Open app<br/>streak ticks to 12 🔥"] --> B["Feed: pinned dues reminder,<br/>article with TL;DR chip"]
    B --> C["Events tab badge logic:<br/>'Next Up' hero — MAD prelim in 19 days"]
    C --> D["Event detail: RSVP 'Going'"]
    D --> E{"Conflict?"}
    E -- yes --> F["Banner: overlaps practice round —<br/>Maya moves her slot"]
    E -- no --> G["Reminders: 1 week + 1 day + 1 hour<br/>Add to iPhone calendar (write-only)"]
    G --> H["'Prep with Pitch Coach' card"]
    H --> I["Rehearses 7-minute run;<br/>scored 84: pacing tip + 2 fillers flagged"]
    I --> J["Saves session — trend line climbs"]
```

Beats worth narrating to judges:

- **The streak is the hello.** It advances on launch via `StreakEngine` (UTC day math, rollback-proof) — engagement mechanics with rules, not vibes.
- **TL;DR chips respect attention.** Long articles carry a one-line summary; tap to expand. The full text is always one gesture away — summaries assist reading, never replace it.
- **Conflict detection is a guardrail, not a gate.** Pulse warns about overlapping RSVPs and lists the collision; the member decides. Calendar math belongs to the app, decisions belong to the human.
- **Pitch Coach closes the loop.** The event that scared Maya is the same screen that offers the rehearsal tool — prep lives where the anxiety lives. Audio and transcript stay on-device; the score is deterministic, so improvement between sessions is real signal.

## 3. Officer Journey — "Dev runs the chapter from his phone"

```mermaid
flowchart LR
    A["Profile → Chapter Pulse"] --> B["Health ring 72:<br/>'healthy: members showing up'"]
    B --> C["Bar: 7-day actives ·<br/>Line: 8-week engagement ·<br/>Donut: event mix"]
    C --> D["Insight: webinars underweighted —<br/>schedules one"]
    A2["Feed: long-press own post"] --> B2["Pin to chapter feed"]
    B2 --> C2["Pinned announcement floats<br/>to top for every member"]
    A3["Community → social strip"] --> B3["IG grid + X cards + four<br/>deep links — one tap each"]
```

- **One glance, one number.** The health ring composes actives, RSVP rate, and trend into a single 0–100 read; the supporting charts justify it. Quiet chapters get a nudge line, not a guilt trip.
- **Pinning is moderation-shaped.** Only officers of that chapter see the pin action (context menu), pins float to page top, and the act is optimistic-with-rollback like every write.
- **Distribution stops being re-typing.** The chapter's Instagram, X, LinkedIn, and TikTok are deep-linked from the Community tab; every post carries the native share sheet, so cross-posting is one gesture.

## 4. Conference Micro-Journey — the Radar minute

At NLC, between sessions: open Radar (full-screen), see orbs orbiting on distance rings — gold-ringed ones are people you already know. Tap an orb → bottom card with the member's profile → *Connect*. Scan a paper business card at the adviser booth → Vision OCR → parsed contact draft → saved to the same network. Five connections unlocks the *Connector* badge.

Privacy posture, stated where it's felt: radar is **two-way and opt-in** (you must be discoverable to see others), the screen says it only runs inside conference geofences, and the demo labels its proximity feed as simulated.

## 5. Friction Log (what we removed)

| Friction found | Fix shipped |
|---|---|
| Empty feed on first run feels dead | Seeded world: 12 chapters, 200 members, 60+ posts — the app is *alive* at minute zero |
| Form errors read as blame | Specific, instructive copy; VoiceOver announces changes; haptic warning, not buzz-spam |
| 3D wow vs. motion sensitivity | Reduce Motion / reduce-effects → equivalent 2D fallbacks, automatically |
| Demo-day permission roulette | Every permissioned feature has a zero-permission path |
| "Where did my tab state go?" | Tabs keep scroll/view-model state alive across switches (ZStack root, not a switch) |
