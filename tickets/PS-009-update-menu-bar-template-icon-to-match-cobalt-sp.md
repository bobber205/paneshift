---
id: PS-009
type: task
title: Update Menu Bar Template Icon to Match Cobalt Split Pane App Icon
feature: preferences-window
parent:
status: done
model: Gemini 4 Helium (Low)
touches: [Sources/PaneShift/StatusIcon.swift, docs/menu-bar-icon.png]
owner: Gemini 4 Neon
branch:
pr:
blocked_on:
created: 2026-12-23
updated: 2026-12-23
---
## Why
`StatusIcon.swift` still draws the original `windows-like-windows` rectangle icon (a screen with a solid left pane and outlined right pane, no arrow). Now that PaneShift's app icon is **Cobalt Split Pane** (`docs/assets/icon.png` — a rounded split display frame with a solid left pane, lighter right pane, and crisp center-right horizontal shift arrow `→`), the menu bar template icon should match that silhouette.

## What
- Update `Sources/PaneShift/StatusIcon.swift` (`draw(in:color:)`) to render a crisp 18×18pt macOS template silhouette matching `docs/assets/icon.png`:
  - Rounded outer display bezel, solid left pane, outlined/translucent right pane, and a clean center-right horizontal shift arrow (`→`) bridging across the center seam (knocked out / high-contrast so it reads cleanly in both Light and Dark menu bars at @1x and @2x).
- Regenerate `docs/menu-bar-icon.png` via `swift run PaneShift --render-icon docs/menu-bar-icon.png` and visually inspect it in both light and dark swatches.

## Acceptance criteria
- [x] Menu bar icon renders as a crisp macOS template image (`isTemplate = true`) matching the Cobalt Split Pane silhouette with its center shift arrow.
- [x] Legible at 18×18pt in both Light and Dark macOS menu bars.
- [x] `docs/menu-bar-icon.png` is regenerated and matches the new icon.
- [x] `swift test` and `./build.sh install` pass cleanly.

## Verification
- Regenerated `docs/menu-bar-icon.png` via `swift run PaneShift --render-icon docs/menu-bar-icon.png` and visually inspected light & dark swatches — crisp rounded split panes with knocked-out horizontal shift arrow (`→`).


## Notes


## Log
- 2026-12-23 (Gemini 4 Neon) Created.
- 2026-12-23 (Gemini 4 Neon) Redesigned StatusIcon template silhouette with center shift arrow matching Cobalt Split Pane and regenerated docs/menu-bar-icon.png
