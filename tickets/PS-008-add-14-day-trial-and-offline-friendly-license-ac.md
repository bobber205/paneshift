---
id: PS-008
type: task
title: Add 14-Day Trial and Offline-Friendly License Activation (Lemon Squeezy / Paddle)
feature: release-and-distribution
parent:
status: todo
model: Gemini 4 Neon (Low)
touches: [Sources/PaneShift/Licensing/, Sources/PaneShift/Preferences/]
owner:
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
Per `docs/GTM.md`, direct distribution at **$3.99 once** (or **$4.99 regular / $2.99 launch**) via Lemon Squeezy or Paddle needs a low-friction 14-day free trial and simple one-time license key activation so users can try PaneShift immediately and unlock it permanently without subscriptions or always-online DRM.

## What
- Add a lightweight `LicenseManager` supporting:
  - Automatic 14-day local free trial with subtle remaining-days indicator in Preferences (never nagging mid-workflow).
  - One-time license key entry & activation against Lemon Squeezy (or Paddle) license API, caching signed/verified activation locally so PaneShift works 100% offline afterward.
  - Deactivate license button for moving to a new Mac.
- Add a clean **License** section in the `General` tab (or compact sheet) with `Enter License Key…` and `Buy PaneShift ($3.99)` link.

## Acceptance criteria
- [ ] Fresh installs start a clean 14-day trial with full functionality and zero telemetry.
- [ ] Valid license keys activate cleanly and persist offline across restarts without phoning home on every launch.
- [ ] Users can deactivate/transfer a license key from Preferences.
- [ ] Unit tests cover trial expiration math and offline license state persistence.

## Verification


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
