---
id: PS-005
type: task
title: "Implement Behavior Tab (Width Cycles, Edge-Before-Cross, Preserve Snap, Maximize Toggle)"
feature: preferences-window
parent:
status: done
model: Gemini 4 Neon (Low)
touches: [Sources/WindowGeometry/Layout.swift, Sources/PaneShift/WindowMover.swift, Sources/PaneShift/Preferences/, Tests/WindowGeometryTests/LayoutTests.swift]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
Mockup `#1` includes a dedicated **Behavior** tab, and right now every layout rule in `Layout.swift` and `WindowMover.swift` is hardcoded (`[1/2, 1/3, 2/3]`, always jump displays before snapping, always beep on failure, maximize cannot toggle back). Giving power users clean toggles here is what turns a personal utility into a $1.99–$2.99 Mac App Store product worth buying over built-in tiling.

## What
- Add a `LayoutOptions` value type in `Sources/WindowGeometry/Layout.swift` supporting:
  - **Width Cycle Preset:** `½ → ⅓ → ⅔` (default), `½ → ⅔ → ⅓`, `½ → ¼ → ¾`, or `½ only`.
  - **Multi-Monitor Crossing Mode:**
    - *Move to next screen first* (current default: jumps displays immediately, snaps at outer edge), OR
    - *Snap to screen edge before crossing* (Windows `Win+Arrow` style: snaps to edge on current screen first, next press crosses to neighboring display).
  - **Preserve snap width across displays** toggle (default ON; when OFF, moving across monitors uses proportional placement).
  - **Apply Window Gap to Maximize** toggle (default ON; when OFF, `⌥⌘F` fills edge-to-edge even when a snap gap is set).
- Add **Maximize Restore Toggle** in `WindowMover.swift` (optional toggle, default ON: pressing `⌥⌘F` on an already-maximized window restores its pre-maximize frame).
- Add **Play alert sound on unavailable move** toggle (controls `NSSound.beep()` when window is fullscreen or unfocused).
- Build the grouped inset **Behavior** tab UI in `Preferences` exposing all of the above cleanly.

## Acceptance criteria
- [x] All width cycle presets, edge-before-cross mode, preserve-snap toggle, and maximize-gap toggle are implemented in `WindowGeometry` with unit tests in `LayoutTests.swift`.
- [x] Pressing `⌥⌘F` twice restores the window's prior frame when Maximize Restore Toggle is enabled.
- [x] Alert beep can be muted from the `Behavior` tab.
- [x] All `Behavior` controls persist via `PreferencesStore` and reset cleanly via `Reset Defaults`.

## Verification
- `swift test` — 28/28 tests passing, including `widthCyclePresetsDriveSnapFractions`, `snapEdgeFirstSnapsBeforeCrossingDisplays`, `preserveSnapFalseUsesProportionalCrossScreenMove`, and `maximizeRespectsApplyGapToMaximizeOption`.


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Wired width cycles, snap-before-cross mode, preserve-snap toggle, maximize gap & restore toggle, and mute-beep into Layout & WindowMover
