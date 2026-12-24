---
id: PS-003
type: task
title: Support Configurable Window Gap (0-16 px) in WindowGeometry and WindowMover
feature: preferences-window
parent:
status: done
model: Gemini 4 Helium (Medium)
touches: [Sources/WindowGeometry/Layout.swift, Sources/PaneShift/WindowMover.swift, Tests/WindowGeometryTests/LayoutTests.swift]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
`docs/assets/prefs-mockup.png` includes a `Window Gap` slider (`0–16 px`), and macOS users who love clean visual breathing room around snapped windows expect configurable padding. Today `WindowGeometry/Layout.swift` snaps strictly flush edge-to-edge with zero gap support.

## What
- Add `gap: CGFloat = 0` (and `applyGapToMaximize: Bool = true`) to `Layout.place`, `Layout.snapped`, `Layout.detectSnap`, and `Layout.maximize` in `Sources/WindowGeometry/Layout.swift`:
  - Outer edges inset by `gap`; inner split boundary between a left-snapped and right-snapped window leaves an even `gap` gutter (each side inset by `gap / 2` on the inner edge) so two side-by-side windows align symmetrically.
  - `detectSnap` accounts for `gap` so repeated presses continue cycling `½ → ⅓ → ⅔` accurately when gaps are enabled.
- Pass the user's `PreferencesStore.windowGap` from `WindowMover.swift` into `Layout`.
- Wire the bottom-bar `Window Gap` slider (`0–16 px`, snapped to 2 px or 1 px steps) live to `PreferencesStore`.

## Acceptance criteria
- [x] Setting Window Gap to `0 px` preserves exact existing edge-to-edge geometry.
- [x] Setting Window Gap > 0 (e.g., `4 px`, `8 px`, `12 px`) insets outer edges by `gap` and leaves an exact `gap` gutter between paired left/right halves or ⅓ + ⅔ windows.
- [x] `detectSnap` and width cycling (`½ → ⅓ → ⅔`) work accurately with non-zero gaps and when carrying a snap across monitors.
- [x] Unit tests in `Tests/WindowGeometryTests/LayoutTests.swift` cover gapped snapping, cycling, cross-screen carry, and maximize padding.

## Verification
- `swift test` — 28/28 tests passing, including `windowGapCreatesSymmetricalOuterMarginsAndInnerGutter`, `windowGapSupportsDetectSnapCyclingAndCrossScreenCarry`, and `maximizeRespectsApplyGapToMaximizeOption`.


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Implemented symmetrical Window Gap (0-16px) in WindowGeometry & WindowMover with full unit tests
