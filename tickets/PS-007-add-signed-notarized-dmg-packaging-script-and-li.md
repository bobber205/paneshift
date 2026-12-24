---
id: PS-007
type: task
title: Add Signed & Notarized DMG Packaging Script and Lightweight Update Check
feature: release-and-distribution
parent:
status: todo
model: Gemini 4 Helium (Medium)
touches: [build.sh, scripts/, Sources/PaneShift/]
owner:
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
As documented in `docs/GTM.md`, new `AXUIElement` window managers cannot ship in the Mac App Store sandbox — direct distribution via a Developer ID–signed and notarized `.dmg` is the launch channel. Users paying $3.99–$4.99 also expect effortless Gatekeeper-clean installation and update checks.

## What
- Add `scripts/package-dmg.sh` to build universal/arm64 release binary, sign with Developer ID Application certificate (when available, falling back to local signing for dev), submit to Apple `notarytool`, staple ticket, and package a clean styled `dist/PaneShift.dmg`.
- Add a lightweight, zero-dependency update check in `General` tab (queries GitHub Releases / `version.json` on click or optional daily check) that notifies the user when a newer version is available.
- Ensure version bumping (`CFBundleShortVersionString` / `CFBundleVersion`) is driven from a single source of truth before tagging releases.

## Acceptance criteria
- [ ] `scripts/package-dmg.sh` produces a clean `PaneShift.dmg` with `AppIcon.icns` and Applications symlink.
- [ ] Supports Developer ID signing + `xcrun notarytool` notarization + stapling via environment/keychain profile.
- [ ] `Check for Updates…` button in `General` tab compares current bundle version against latest release cleanly with zero telemetry.

## Verification


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
