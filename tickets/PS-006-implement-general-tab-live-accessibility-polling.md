---
id: PS-006
type: task
title: "Implement General Tab, Live Permission Status Polling, and First-Launch Onboarding"
feature: preferences-window
parent:
status: done
model: Gemini 4 Helium (Medium)
touches: [Sources/PaneShift/AppDelegate.swift, Sources/PaneShift/WindowMover.swift, Sources/PaneShift/Preferences/]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
Mockup `#1` has a dedicated **General** tab and a live green permission status indicator in the footer. For Mac App Store–only distribution (`PS-007`), a new user needs a friendly, zero-friction first-launch onboarding experience that verifies Shortcuts / Automation readiness (zero custom updaters, zero external download links) and flips the status dot to green automatically once setup is complete.

## What
- Add live permission/backend readiness monitoring while Preferences is open (lightweight polling + `NSApplication.didBecomeActiveNotification` check, stopped when Preferences closes) so the footer dot and `General` tab flip to green automatically once setup/permission completes.
- Implement the **General** tab UI (Mac App Store–clean: zero custom updater, zero external buy/download links):
  - **Window Control Setup / Permissions** card with live status badge and one-click setup / System Settings deep-link button (aligned with `PS-007`).
  - **Launch at Login** toggle (`SMAppService.mainApp`) with clear inline error feedback if registration fails.
  - **Show Menu Bar Icon** toggle (re-opening PaneShift from Applications/Spotlight opens Preferences when the menu bar icon is hidden).
  - **About & Diagnostics** section: PaneShift Cobalt Split Pane app icon, version & build number, and button to copy the `log stream` diagnostic command.
- First-launch onboarding: when the sandboxed backend isn't set up yet on first launch, open the Preferences window automatically so the user sees the 5 shortcuts and one-click setup immediately.

## Acceptance criteria
- [x] Completing or revoking required permissions updates the Preferences footer pill and `General` tab automatically within ~1 second without restarting the app.
- [x] First launch without completed setup opens Preferences cleanly with a direct setup button.
- [x] Launch at Login toggle stays synchronized with `SMAppService.mainApp.status` across both the menu bar and Preferences window.
- [x] `General` tab contains zero custom update checkers or non-App-Store links, displays the PaneShift icon and version, and works cleanly in Light and Dark mode.

## Verification
- Implemented 1s timer + `didBecomeActiveNotification` polling in `PreferencesStore` (automatically stopped on `windowWillClose`), first-launch onboarding open when `!bridgeStatus.isReady`, BuildInfo + Copy Diagnostic Log Command buttons in `General` tab, zero external links or custom updaters.


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Added 1s live bridge status polling while Preferences is open, first-launch onboarding open, and Copy Diagnostic Log Command
