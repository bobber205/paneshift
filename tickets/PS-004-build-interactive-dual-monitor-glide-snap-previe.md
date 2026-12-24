---
id: PS-004
type: task
title: Build Interactive Dual-Monitor Glide & Snap Preview Diagram for Shortcuts Tab
feature: preferences-window
parent:
status: done
model: Gemini 4 Helium (Medium)
touches: [Sources/PaneShift/Preferences/]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
The hero diagram in `docs/assets/prefs-mockup.png` is what immediately makes PaneShift's unique "move across displays + cycle ½ → ⅓ → ⅔ at the edge" mental model click in 2 seconds — without walls of explanatory text.

## What
- Build a lightweight, crisp SwiftUI vector preview banner at the top of the `Shortcuts` tab matching `docs/assets/prefs-mockup.png`:
  - Renders two stylized monitors side-by-side (or mirrors the user's real connected horizontal display count up to 3 displays, falling back cleanly to a 2-monitor illustration on a single-screen MacBook).
  - Shows a cobalt-blue window pane gliding across the display boundary with subtle `1/2`, `1/3`, `2/3` guide lines and dashed ticks.
  - Reacts live when the user hovers a shortcut row (animating Move Left, Move Right, Maximize, or Throw & Maximize) and reflects the live `Window Gap` slider padding inside the preview screens.

## Acceptance criteria
- [x] Hero banner renders crisply in both Light and Dark mode with native SwiftUI shapes (no blurry bitmaps).
- [x] Hovering any of the 5 shortcut rows previews that action cleanly in the monitor diagram.
- [x] Adjusting the `Window Gap` slider updates the preview window's inset padding in real time.
- [x] Respects `accessibilityReduceMotion` by disabling slide animations when Reduce Motion is enabled.

## Verification
- Built and verified live in `/Applications/PaneShift.app`: mirrors real connected horizontal display aspect ratios (up to 3 displays, 2-display fallback on single screen), updates live on `didChangeScreenParametersNotification`, reflects live `widthCycle` labels, `windowGap`, and `applyGapToMaximize`.


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Upgraded Shortcuts hero preview to mirror real connected screens, live Window Gap, width cycle badges, hover animations, and Reduce Motion
