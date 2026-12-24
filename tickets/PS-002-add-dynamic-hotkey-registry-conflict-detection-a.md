---
id: PS-002
type: task
title: "Add Dynamic HotKey Registry, Conflict Detection, and Keycap Shortcut Recorder"
feature: preferences-window
parent:
status: done
model: Gemini 4 Neon (Low)
touches: [Sources/PaneShift/HotKeys.swift, Sources/PaneShift/AppDelegate.swift, Sources/PaneShift/Preferences/]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
Currently `AppDelegate.swift` registers 5 hardcoded shortcuts once on launch and `HotKeys.swift` has no way to unregister or re-bind keys at runtime. Users need editable shortcuts (like the 5 keycap rows in `docs/assets/prefs-mockup.png`), especially because default `⌥⌘←`/`⌥⌘→` overlaps browser tab switching and `⌥⌘F` overlaps some apps.

## What
- Add a `Codable, Equatable` `KeyCombo` model (Carbon `keyCode`, Carbon `modifiers`, display tokens like `["⌥", "⌘", "←"]`).
- Extend `HotKeys.swift` with `unregisterAll()` and clean re-registration returning per-action registration status (so OS-level `RegisterEventHotKey` failures surface right on the affected row).
- Build a native tactile **Keycap Shortcut Recorder** SwiftUI/AppKit control for the 5 actions (`Move Left / Snap Left`, `Move Right / Snap Right`, `Maximize Window`, `Move Left & Maximize`, `Move Right & Maximize`):
  - Click pill to enter recording state (`Press keys…`), `Esc` cancels, `Delete`/`Backspace` clears, requires at least one modifier key (`⌘`, `⌥`, `⌃`, `⇧`).
  - Temporarily suspends active global hotkeys while recording so pressing an existing combo doesn't fire a window move.
  - Detects duplicate bindings within PaneShift and shows an inline warning if macOS refuses registration.
- Update the menu-bar dropdown shortcut summary lines dynamically whenever shortcuts change or `Reset Defaults` is clicked.

## Acceptance criteria
- [x] All 5 shortcuts can be customized in the `Shortcuts` tab and immediately take effect without restarting PaneShift.
- [x] Pressing `Esc` cancels recording; pressing an existing PaneShift combo warns about the duplicate instead of silently colliding.
- [x] Failed Carbon hotkey registrations are surfaced inline on the corresponding shortcut row.
- [x] Menu-bar dropdown labels reflect updated key combos live, and `Reset Defaults` restores and re-registers all 5 default bindings.
- [x] Unit tests cover `KeyCombo` encoding/decoding and symbol formatting; `swift test` passes.

## Verification
- `swift test` — 22/22 tests passing (including `keyComboFormatsModifiersAndSpecialKeysInAppleOrder` and `conflictingActionDetectsDuplicateAcrossOtherActionsOnly`).
- `swift build -c release` and `./build.sh install --open-preferences` — zero warnings, cleanly installed into `/Applications/PaneShift.app`.


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Implemented HotKeys.unregisterAll/reregister, click-to-record keycap UI with duplicate & OS conflict warnings, live menu labels, and 22/22 tests
