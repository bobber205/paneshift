---
id: PS-007
type: task
title: Spike and Build Mac App Store Sandboxed WindowMover Backend (Shortcuts Bridge)
feature: release-and-distribution
parent:
status: in-progress
model: Gemini 4 Neon (Low)
touches: [Sources/PaneShift/WindowMover.swift, Sources/PaneShift/SandboxBridge/, Sources/WindowGeometry/]
owner: Gemini 4 Neon
branch: ticket/PS-007-mas-sandboxed-window-mover
pr:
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
- [ ] Sandboxed build (`com.apple.security.app-sandbox = true`) moves and snaps windows across multiple displays and cycles `½ → ⅓ → ⅔` without using `AXUIElement` or Accessibility entitlements.
- [ ] Latency and multi-monitor behavior (mixed DPI, negative origin screens, fullscreen skip) are measured and documented in the ticket notes.
- [ ] One-click first-run Shortcut installation & Automation permission check works cleanly on a clean user session.
- [ ] `swift test` passes with zero regressions in `WindowGeometryTests`.

## Verification


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Claimed on ticket/PS-007-mas-sandboxed-window-mover.
