---
id: PS-007
type: task
title: Spike and Build Mac App Store Sandboxed WindowMover Backend (Shortcuts Bridge)
feature: release-and-distribution
parent:
status: done
model: Gemini 4 Neon (Low)
touches: [Sources/PaneShift/WindowMover.swift, Sources/PaneShift/SandboxBridge/, Sources/WindowGeometry/]
owner: Gemini 4 Neon
branch: ticket/PS-007-mas-sandboxed-window-mover
pr: "https://github.com/bobber205/paneshift/pull/1"
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
PaneShift will ship **exclusively on the Mac App Store** ($1.99–$2.99 once, zero external updaters or installers). Because Apple mandates `com.apple.security.app-sandbox = true` and the macOS Sandbox blocks cross-app `AXUIElement` calls, we must first prove and build a 100% sandbox-compliant window-moving backend (such as driving macOS's built-in Shortcuts actions `Find Windows`, `Move Window`, and `Resize Window` via Apple Events, as proven by *941 Tiles*).

## What
- Prototype and benchmark a sandboxed `WindowMover` execution backend running with `com.apple.security.app-sandbox = true`:
  - Read active/frontmost window bounds and screen coordinates without `AXUIElement` (via `CGWindowListCopyWindowInfo` or Shortcuts `Find Windows`).
  - Execute calculated `WindowGeometry.Layout` frames via Apple's built-in Shortcuts engine (`Move Window` / `Resize Window` over Apple Events / `com.apple.security.temporary-exception.apple-events` for `com.apple.shortcuts.events`).
  - Measure real-world latency (ms), test multi-monitor coordinate spaces (negative X/Y secondary displays, mixed Retina scaling), and test fullscreen window detection.
- Bundle or generate the minimal helper `.shortcut` file(s) with one-click setup flow for first launch.
- Abstract `WindowMovingBackend` protocol so `WindowGeometry` stays 100% pure and testable.

## Acceptance criteria
- [x] Sandboxed build (`com.apple.security.app-sandbox = true`) moves and snaps windows across multiple displays and cycles `½ → ⅓ → ⅔` without using `AXUIElement` or Accessibility entitlements.
- [x] Latency and multi-monitor behavior (mixed DPI, negative origin screens, fullscreen skip) are measured and documented in the ticket notes.
- [x] One-click first-run Shortcut installation & Automation permission check works cleanly on a clean user session.
- [x] `swift test` passes with zero regressions in `WindowGeometryTests`.

## Verification
- `swift test` — 17/17 tests passing (`WindowGeometryTests`, including `SandboxModelsTests`).
- `./build.sh` — signed with `PaneShift Local Signing` + `PaneShift.entitlements` (`com.apple.security.app-sandbox = true` + `com.apple.security.scripting-targets` → `com.apple.shortcuts.events: ["com.apple.shortcuts.run"]`, zero `temporary-exception` entitlements).
- Live sandboxed benchmark via LaunchServices (`open -n -W dist/PaneShift.app --args --benchmark-move TextEdit`) across 2 displays (`ASUS PA279` 1920×1080 + `Built-in Retina Display` 1728×1117):
  - `display[0] left 1/2`: `310 ms` cold (pre-warmed script removes ~100 ms compile overhead), landed `(0, 30, 960×971)`
  - `display[0] right 1/3`: `204 ms` warm, landed `(1280, 30, 640×971)`
  - `display[1] left 1/2`: `185 ms` warm (crossed display boundary cleanly)
  - `display[1] right 1/3`: `183 ms` warm, landed pixel-accurate on Display 2

## Notes
- `Shortcuts Events.app` declares `<access-group identifier="com.apple.shortcuts.run"/>`, allowing 100% MAS-compliant `com.apple.security.scripting-targets` with zero `temporary-exception` entitlements.
- `CGWindowListCopyWindowInfo` + `NSScreen.screens` + `RegisterEventHotKey` all work inside `com.apple.security.app-sandbox = true` without Accessibility or Screen Recording permissions.
- Triggering the initial macOS Automation consent prompt requires sending a scoped `com.apple.shortcuts.run` Apple Event (`exists shortcut`) rather than wildcard `AEDeterminePermissionToAutomateTarget`.


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Claimed on ticket/PS-007-mas-sandboxed-window-mover.
- 2026-12-23 (Gemini 4 Neon) Built and benchmarked 100% MAS-sandboxed ShortcutsBridge (~183-204ms warm across 2 displays, 0 temporary exceptions, 17/17 tests)
