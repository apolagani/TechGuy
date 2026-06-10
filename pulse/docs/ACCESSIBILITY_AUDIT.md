# Pulse — Accessibility Audit

Target: WCAG 2.2 AA where it maps to native iOS, plus Apple's platform accessibility expectations (VoiceOver, Dynamic Type, Reduce Motion, Reduce Transparency). This is the tangible artifact for the rating sheet's "accessibility features highlighted" line — and the checklist we re-run before conference.

**How to verify live (judges welcome to try):** Settings → Accessibility → VoiceOver on; triple-click side button is configured as the shortcut on the demo device. For motion: Settings → Accessibility → Motion → Reduce Motion, then reopen the profile's trophy cabinet — it becomes the 2D grid with identical content.

---

## 1. Global Mechanisms (apply to every screen)

| Mechanism | Implementation | WCAG / HIG |
|---|---|---|
| Contrast | Token palette audited ≥ 4.5:1 for text on `deepNight`/`midnight` (table in DESIGN_RATIONALE.md §2); `textTertiary` restricted to non-essential labels | 1.4.3 |
| Dynamic Type | All text via scalable system fonts; app-wide range `.xSmall…accessibility1` (~1.4×) — cap documented in §4 | 1.4.4 |
| Reduce Motion | Celebration → fade (no particles); skeleton shimmer freezes; tilt specular off; all three 3D scenes → 2D equivalents | 2.3.3 |
| Reduce Transparency | Glass surfaces render solid `midnight` with edge strokes preserved | 1.4.11 adjacent |
| Status messages | Toasts + form errors announced via `UIAccessibility.post(.announcement)` (`A11y.swift`, `ValidatedField`) | 4.1.3 |
| Touch targets | Interactive elements ≥ 44×44pt (tab items, calendar days at 44pt height, icon buttons padded) | 2.5.8 |
| Color independence | Every color-coded state pairs a symbol or text (event categories: color + unique SF Symbol; RSVP states: icon + label) | 1.4.1 |
| Haptics | Centralized and user-disableable; warning haptic accompanies — never replaces — visible/audible errors | — |
| Keyboard/Full Keyboard Access | Native SwiftUI controls inherit focus support; custom buttons are real `Button`s (not tap gestures) except two labeled cards noted in §3 | 2.1.1 |

## 2. Per-Screen Checklist

Legend: ✅ verified by code review against the checks below · each row re-verified on device before NLC.
Checks: **L** labels/traits complete · **O** logical VoiceOver order · **D** Dynamic Type to cap without loss · **M** Reduce Motion safe · **A** async states announced.

| Screen | L | O | D | M | A | Notes |
|---|---|---|---|---|---|---|
| Onboarding (5 steps) | ✅ | ✅ | ✅ | ✅ | ✅ | Progress dots labeled "Step n of 4"; 3D splash labeled and skipped to static mark under RM; every selectable card exposes `.isSelected` |
| Feed | ✅ | ✅ | ✅ | ✅ | ✅ | Post tiles combine author/time/content into one element with inner actions (react/share) still reachable; reaction button announces count via `accessibilityValue` |
| Event detail | ✅ | ✅ | ✅ | ✅ | ✅ | RSVP buttons expose selected state + hint; reminder toggles are native `Toggle`s; map has descriptive label |
| Calendar (month grid) | ✅ | ✅ | ✅ | ✅ | — | Each day: "Jun 17, today, 2 events" + `.isSelected`; weekday header row hidden from VO (decorative); category dots duplicated by the day list below |
| Resources | ✅ | ✅ | ✅ | ✅ | ✅ | Search field labeled; bookmark buttons state-aware ("Remove bookmark"); rows are single elements with contained actions |
| Community | ✅ | ✅ | ✅ | ✅ | ✅ | Directory rows combined ("Ava Tran, Bayline FBLA, Junior, NV"); connect button names its target |
| Member detail | ✅ | ✅ | ✅ | ✅ | ✅ | Privacy-hidden fields are absent from the tree entirely, not just visually hidden |
| Profile | ✅ | ✅ | ✅ | ✅ | ✅ | Trophy cabinet (3D) carries usage label; RM swaps to grid of labeled buttons — *the fallback is the VO-primary path* |
| Profile edit | ✅ | ✅ | ✅ | ✅ | ✅ | Every field labels + announces errors; chips expose `.isSelected`; photo picker labeled |
| Pitch Coach | ✅ | ✅ | ✅ | ✅ | ✅ | Timer announces elapsed seconds; waveform labeled as level meter; score ring announces "84 out of 100"; tips are plain text |
| Radar | ✅ | ✅ | ✅ | ✅ | ✅ | 3D orbs tappable with scene-level instructions; 2D fallback gives each member "name, distance, connected" — RM/VO users get the *more* granular surface |
| Mentor Match | ✅ | ✅ | ✅ | ✅ | ✅ | Reason chips are text; copy-intro confirms via announced toast |
| Chapter Pulse | ✅ | ✅ | ✅ | ✅ | ✅ | Every chart paired with a sentence-form `accessibilityLabel` (peak actives, trend direction, mix breakdown) — data never lives only in pixels |
| Scanner | ✅ | ✅ | ✅ | ✅ | ✅ | Viewfinder labeled; all OCR output lands in editable, validated, labeled fields; zero-camera paths (photo/sample) keep feature parity |
| Settings | ✅ | ✅ | ✅ | ✅ | ✅ | Native toggles; destructive reset behind a confirmation dialog |
| Toasts/Celebrations | ✅ | ✅ | ✅ | ✅ | ✅ | Celebration is `.isModal` with full text label; toast text announced on show |

## 3. Known Gaps (tracked honestly)

1. **Two tappable cards use `onTapGesture`** (Event detail → "Prep with Pitch Coach"; Profile → "Chapter Pulse"). Both carry `.isButton` traits + hints so VoiceOver treats them correctly, but Full Keyboard Access focus styling is weaker than a real `Button`. Scheduled fix: convert to `Button` wrappers.
2. **Charts** expose summary labels, not per-point audio graphs. Adopting `AXChart` descriptors is the named next step if this shipped.
3. **The 3D scenes themselves** are not element-navigable with VoiceOver — by design, the 2D fallbacks are the accessible representation and carry full parity. We surface this trade-off proactively in Q&A.

## 4. Decision Log

```mermaid
flowchart LR
    A["User setting"] --> B{"Which?"}
    B -->|"Reduce Motion"| C["No particles · fades only ·<br/>2D scenes · static shimmer"]
    B -->|"Reduce Transparency"| D["Solid surfaces,<br/>edges preserved"]
    B -->|"Dynamic Type ≤ accessibility1"| E["All layouts reflow,<br/>tested at cap"]
    B -->|"VoiceOver"| F["Labels + traits + announcements;<br/>fallback surfaces preferred"]
```

- **Type cap at ~1.4×:** beyond `accessibility1`, multi-stat cards truncate semantically (numbers split from labels). We cap and rely on VoiceOver for larger needs; documented in DESIGN_RATIONALE.md §3. Re-evaluated each release.
- **Dark-first contrast strategy:** AA is met against the two darkest tokens, so any glass layering (which only lightens locally behind text containers) cannot reduce contrast below the audited floor.
- **Announcements over focus-stealing:** errors and toasts announce; they never move VoiceOver focus mid-task (focus theft is the worse failure).

## 5. Re-Test Script (pre-conference, ~10 minutes)

1. VoiceOver on → complete onboarding end-to-end by swipe navigation only.
2. Feed: react, share, open a pinned post — confirm count announcements.
3. RSVP to a competition → toggle all three reminders → confirm error copy announces with notifications denied.
4. Reduce Motion on → earn a badge (fresh reset) → verify fade-only celebration; open cabinet (grid) and radar (2D).
5. Dynamic Type to `accessibility1` → walk all five tabs; screenshot anything clipped (expected: none).
6. Reduce Transparency on → confirm glass goes solid, edges remain.
