---
id: PS-001
type: task
title: Build PreferencesStore and Native Sequoia Preferences Window Shell
feature: preferences-window
parent:
status: done
model: Gemini 4 Neon (Low)
touches: [Sources/PaneShift/AppDelegate.swift, Sources/PaneShift/Preferences/]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
PaneShift currently has only a minimal menu-bar dropdown with hardcoded shortcuts and no Preferences window or persistent settings model. To match the approved Native Sequoia Preferences mockup (`docs/assets/prefs-mockup.png`), we need a persistent `PreferencesStore` and a clean SwiftUI + AppKit Preferences window shell.

## What
- Add a `PreferencesStore` (`ObservableObject`, backed by `UserDefaults`) storing shortcut bindings, `windowGap` (0–16 px, default 0), width cycle preset, multi-monitor behavior flags, and sound/feedback preferences, plus `resetDefaults()`.
- Add a singleton `PreferencesWindowController` (`NSWindowController` hosting SwiftUI views) implementing the `#1 Native Sequoia` design (adaptive Light/Dark macOS system materials):
  - Centered top toolbar icon tabs: **Shortcuts**, **Behavior**, **General**.
  - Persistent bottom status strip: live **System Permission / Shortcuts Ready** status indicator (matching `PS-007`'s MAS-sandboxed backend), **Launch at Login** toggle, **Window Gap** slider (`0–16 px`), and **Reset Defaults** button.
- Add `Preferences…` (`⌘,`) to the menu bar dropdown in `AppDelegate.swift` and activate the app cleanly when opening the window (keeping `.accessory` activation policy when closed).

## Acceptance criteria
- [x] Clicking `Preferences…` in the menu bar opens and focuses the `PaneShift Preferences` window cleanly above other windows.
- [x] Window implements centered `Shortcuts | Behavior | General` toolbar tabs and the bottom status strip matching `docs/assets/prefs-mockup.png`.
- [x] All settings persist across app restarts via `UserDefaults` and `Reset Defaults` restores defaults cleanly.
- [x] Works cleanly in both macOS Light Mode and Dark Mode with zero third-party dependencies.
- [x] `swift build` and `swift test` pass.

## Verification
- `swift test` — 20/20 unit tests passing (`LayoutTests`, `SandboxModelsTests`, `PreferencesModelTests`).
- `./build.sh` — clean zero-warning release build signed with `PaneShift Local Signing` + `PaneShift.entitlements`.
- Launched `dist/PaneShift.app --args --open-preferences` to verify Native Sequoia Preferences window opens cleanly with live `Shortcuts Ready` status.


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Built PreferencesModel, PreferencesStore, and Native Sequoia PreferencesWindowController matching #1 mockup (20/20 tests, 0 warnings)
