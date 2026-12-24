---
id: PS-006
type: task
title: "Implement General Tab, Live Accessibility Polling, and First-Launch Onboarding"
feature: preferences-window
parent:
status: todo
model: Gemini 4 Helium (Medium)
touches: [Sources/PaneShift/AppDelegate.swift, Sources/PaneShift/WindowMover.swift, Sources/PaneShift/Preferences/]
owner:
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
Mockup `#1` has a dedicated **General** tab and a live `● Accessibility Granted` status indicator in the footer. Today `AccessibilityAccess.isGranted` is only checked when opening the menu bar dropdown, and on first launch a brand-new user gets only a bare system Accessibility prompt with no friendly onboarding window explaining what PaneShift does or confirming when access is granted.

## What
- Add live Accessibility permission monitoring while Preferences is open (lightweight 1s timer + `NSApplication.didBecomeActiveNotification` check, automatically stopped when Preferences closes) so the footer dot and `General` tab flip to green **Accessibility Granted** the instant the user toggles PaneShift ON in System Settings.
- Implement the **General** tab UI:
  - **Accessibility Access** card with live status badge and one-click `Open Accessibility Settings…` button.
  - **Launch at Login** toggle (`SMAppService.mainApp`) with clear inline error feedback if registration fails.
  - **Show Menu Bar Icon** / startup behavior options (re-opening the app from Applications/Spotlight opens Preferences if menu bar icon is hidden).
  - **About & Diagnostics** section: PaneShift app icon (`docs/assets/icon.png`), version & build number, link to GitHub/support, and button to copy the `log stream` diagnostic command.
- First-launch onboarding: when Accessibility is not yet granted on first launch, open the Preferences window automatically so the user sees the 5 shortcuts and clear Accessibility status immediately.

## Acceptance criteria
- [ ] Granting or revoking Accessibility in System Settings updates the Preferences footer pill and `General` tab automatically within ~1 second without restarting the app.
- [ ] First launch without Accessibility permission opens Preferences cleanly with a direct button to System Settings → Privacy & Security → Accessibility.
- [ ] Launch at Login toggle stays synchronized with `SMAppService.mainApp.status` across both the menu bar and Preferences window.
- [ ] `General` tab displays the PaneShift icon, bundle version, and works cleanly in Light and Dark mode.

## Verification


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
