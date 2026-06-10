# Pulse — Design Rationale

Why dark glass, why these colors, why these springs — the document behind the "UX Design: design rationale" rating-sheet line.

---

## 1. Why "Liquid Glass," and why dark-first

The design language is layered translucency over a deep night gradient: real material blur, a directional tint, a 1px edge highlight, and a specular streak that drifts with device attitude. Three reasons, in priority order:

1. **Focus.** Glass surfaces establish hierarchy without hard borders — content floats, chrome recedes. On a 6-inch screen dense with feed posts, events, and charts, depth does the grouping work that lines would otherwise clutter.
2. **Brand energy.** FBLA's identity is professional blue and gold. On white, that reads corporate; on deep night (#0A0E1A), the same blue glows and the gold becomes celebratory. Judges see "premium consumer app," members see "this isn't homework."
3. **Platform fluency.** iOS 26 made Liquid Glass the system design language; Pulse adopts the native `glassEffect` material where the SDK provides it and renders an equivalent layered recipe on iOS 17–25 (one compatibility seam, `Glass.swift`). The app looks like it belongs to the OS it ships on.

Dark-first is also an honesty decision: conference demos happen in dim ballrooms, and OLED black backgrounds make the 60fps glass shine. A "follow system appearance" toggle exists in Settings; dark is the home court.

## 2. Color System

Tokens (`Tokens.swift`) are byte-identical with the icon generator script — one palette, two renderers.

| Token | Hex | Role | Contrast on deepNight |
|---|---|---|---|
| `textPrimary` | #F9FAFB | body/headlines | 17.4:1 (AAA) |
| `textSecondary` | #9CA3AF | metadata | 7.6:1 (AA+) |
| `textTertiary` | #6B7280 | de-emphasized labels only, never body | 4.6:1 |
| `fblaBlue` | #005DAA | brand fills (white text on top: 5.9:1) | — |
| `fblaBlueLight` | #2684D2 | links/active accents on dark | 5.0:1 |
| `fblaGold` | #FFC72C | celebration, officer status | 12.4:1 |
| `accentCyan` | #22D3EE | live/realtime signals (radar, TL;DR, trends) | 10.7:1 |
| `accentMagenta` | #E879F9 | practice/performance domain | 9.1:1 |
| `success/warning/danger` | #10B981 / #F59E0B / #EF4444 | semantic states | ≥ 4.6:1 |

Rules: brand blue means *interactive or brand*, gold means *earned or official*, cyan means *happening now*. Color never carries meaning alone — every status pairs with an SF Symbol or label (WCAG 1.4.1).

## 3. Typography

System SF Pro at a four-step scale (34/22/17/13 + 11 for chips), declared once in `Typography.swift`. System font buys Dynamic Type, optical sizing, and monospaced-digit variants (timers, counters, scores never jitter) with zero font licensing. Dynamic Type is supported up to ~1.4× (`.accessibility1` cap): beyond that, multi-column cards would truncate meaning; capping is the documented trade-off (ACCESSIBILITY_AUDIT.md §4) and large-type users keep every feature.

## 4. Motion Physics

All user-initiated motion is spring-driven — no linear easing anywhere. The three tokens convert the PRD's physics constants into SwiftUI's response/damping form:

| Token | Source physics | Converted | Used for |
|---|---|---|---|
| `standard` | k=220, c=18, m=1 | response 0.42, damping 0.61 | filters, selections, list changes |
| `soft` | k=140, c=24, m=1 | response 0.53, damping 1.0 | overlays, specular drift, screen-level fades |
| `snappy` | k=320, c=14, m=0.8 | response 0.31, damping 0.44 | button presses, tab pill |

Motion principles: every tap gives a light haptic (one dispatcher, `Haptics.swift`, silenceable in Settings); loading is skeleton shimmer, never spinners (the lone `PulseSpinner` is reserved for blocking transitions); the achievement drop uses a heavier spring + rigid haptic timed to "impact." `Reduce Motion` collapses celebrations to fades, freezes shimmers, parks the tilt specular, and swaps all three 3D scenes for their 2D equivalents.

```mermaid
flowchart TD
    A[Motion request] --> B{Reduce Motion or<br/>reduce-effects or<br/>Low Power?}
    B -- no --> C[Spring animation + haptic<br/>3D scene where designed]
    B -- yes --> D[Crossfade only · no particles<br/>2D fallback view · tilt off]
    C & D --> E[Same information,<br/>same tap targets]
```

## 5. The Glass Recipe (and its accessibility valve)

`GlassCard` layers: ultra-thin material → tint gradient (lighter top-left, darker bottom-right, implying a consistent global light source) → 1px `white@0.18` edge → optional tilt-driven specular streak → 24pt soft shadow. Radius 22 for cards, 14 for nested surfaces, capsules for controls — "rounded liquid."

Two valves: `Reduce Transparency` replaces blur with solid `midnight` (the edge stroke keeps hierarchy legible), and the specular layer is opt-in per surface (`tilt: true` on heroes only) because every live consumer keeps CoreMotion running — battery is a design constraint too.

## 6. Iconography

The Pulse mark — blue diamond, gold edge, radar wave with a leading dot — is drawn twice from the same math: once by `scripts/generate_appicon.mjs` (the app icon) and once in SwiftUI (`PulseMark.swift`). It appears as the app icon, the loading indicator's core, achievement framing, and share-card watermarking; the wave alone seeds the waveform and radar sweep motifs. One mark, one story: *the diamond is FBLA, the wave is engagement moving through it.* In-app glyphs are SF Symbols for optical consistency with iOS; event categories pair color + unique symbol so charts and chips survive color-blind viewing.

## 7. Empty States, Errors, and Voice

Every empty state is one sentence plus at most one CTA ("Your week looks open. Let us find an event."). Error voice is specific and forward-looking — the semantic validators return sentences like *"That email belongs to Bayline High School — pick the Bayline FBLA chapter, or use your own school email."* Toasts auto-dismiss, never block, and are announced to VoiceOver. The app speaks like a sharp chapter president: warm, brief, certain.

## 8. Trade-offs We'll Defend in Q&A

- **Dark-only-by-default** over dual themes: one theme polished beats two themes passable; the toggle exists for daylight reading.
- **Generated imagery** over stock photos: zero licensing, zero network, deterministic demos — at the cost of photographic warmth; avatars compensate with name-seeded gradient identities.
- **Type cap at ~1.4×** over unbounded scaling: layout integrity for the 99th percentile; VoiceOver covers the tail completely.
- **Custom calendar grid** over `UICalendarView`: full control of dots, glass, and a11y labels at the cost of ~150 lines we now own (and test).
- **Floating tab bar** over system tab bar: the glass language demands it; we re-implemented the selection traits and labels so VoiceOver loses nothing.
