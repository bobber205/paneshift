---
id: PS-008
type: task
title: Mac App Store Packaging, Sandbox Entitlements, Privacy Policy, and App Review Notes
feature: release-and-distribution
parent:
status: todo
model: Gemini 4 Helium (Medium)
touches: [build.sh, scripts/, docs/APP_REVIEW_NOTES.md, docs/PRIVACY_POLICY.md, PaneShift.entitlements]
owner:
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
PaneShift will be distributed **exclusively on the Mac App Store** for a nominal one-time fee ($1.99–$2.99), with zero custom updaters, zero third-party license keys, and zero non-App-Store install paths. We need clean MAS archive signing, sandbox entitlements, and App Review documentation (following PasteDeck's `docs/APP_REVIEW_NOTES.md` pattern).

## What
- Create `PaneShift.entitlements` with `com.apple.security.app-sandbox = true` and only the minimal MAS-accepted entitlements required by the `PS-007` sandboxed backend.
- Add MAS archive & `.pkg` build script (`Mac App Distribution` + `Mac Installer Distribution` signing, universal arm64+x86_64 or Apple Silicon build, single-source `CFBundleShortVersionString` / `CFBundleVersion` bump check).
- Confirm zero custom update checkers, zero external download links, and zero references to non-App-Store installation paths remain in the app UI.
- Write `docs/PRIVACY_POLICY.md` (`Data Not Collected`, 100% local) and `docs/APP_REVIEW_NOTES.md` with clear step-by-step reviewer instructions for testing shortcuts, Preferences, and one-time Shortcuts setup.

## Acceptance criteria
- [ ] App builds and runs cleanly with `com.apple.security.app-sandbox = true` and passes `xcrun altool` / App Store Connect validation.
- [ ] Zero custom update mechanisms or external install/buy links exist in the app UI.
- [ ] `docs/PRIVACY_POLICY.md` and `docs/APP_REVIEW_NOTES.md` are complete and ready for App Store Connect submission at $1.99–$2.99 paid upfront.
- [ ] `AppIcon.icns` (1024×1024 Cobalt Split Pane) and all required MAS metadata/screenshots are validated.

## Verification


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
