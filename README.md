<p align="center">
  <img src="docs/assets/icon.png" alt="PaneShift app icon" width="108">
</p>

# PaneShift

A fast, native macOS menu-bar window snapper and multi-monitor manager — **100% Mac App Store App Sandbox–compliant, zero Accessibility permissions, zero third-party dependencies, zero network access, zero telemetry.**

*(Formerly `windows-like-windows` · Designed for the Mac App Store.)*

![Menu bar icon](docs/menu-bar-icon.png)

## Default Shortcuts (All Customizable in Preferences `⌘,`)

| Shortcut | What it does |
|---|---|
| `⌥⌘←` | Snap to the left edge of the current screen and cycle widths (`½ → ⅓ → ⅔`). |
| `⌥⌘→` | Snap to the right edge of the current screen and cycle widths (`½ → ⅓ → ⅔`). |
| `⌥⌘↑` | Snap to top half — or slice an already-snapped left/right pane into a top quarter. |
| `⌥⌘↓` | Snap to bottom half — or slice an already-snapped left/right pane into a bottom quarter. |
| `⌥⌘F` | Maximize the window on its current screen (press again to toggle-restore its prior frame). |
| `⌃⌥⌘←` | Move the window to the display on the left (preserving snapped or maximized state). |
| `⌃⌥⌘→` | Move the window to the display on the right (preserving snapped or maximized state). |
| `⇧ Shift` + Drag | Activate the 60 FPS golden Metal metaball guide to snap flush beside any visible window on drop *(plain dragging stays 100% native macOS)*. |

Width cycles (`½ → ⅓ → ⅔`, `½ → ⅔ → ⅓`, `½ → ¼ → ¾`, `½ only`), `Window Gap 0–16 px`, multi-monitor crossing mode, and magnetic drag modifier (`⇧` / `⌥` / `⌃`) are all configurable in **Preferences → Behavior**.

## Architecture (Mac App Store Sandboxed)

- Runs cleanly inside `com.apple.security.app-sandbox = true` using only Apple's official scripting-target entitlement (`com.apple.security.scripting-targets` → `com.apple.shortcuts.events: ["com.apple.shortcuts.run"]`) — **zero `temporary-exception` entitlements** and **zero Accessibility permissions**.
- Pure layout & occlusion-culling math lives in `Sources/WindowGeometry` (zero AppKit dependency); window inspection uses sandbox-safe `NSScreen` + `CGWindowListCopyWindowInfo`; moves run via the bundled Apple-signed `Resources/PaneShift Move.shortcut` (with exact pre-move bounds filtering + fallback) through `Shortcuts Events`.

## Local Development & Packaging

```sh
swift test                                        # 37 geometry, fusion & settings unit tests
scripts/make-signing-cert.sh                      # once, so Automation grant survives local rebuilds
./build.sh install                                # build & install /Applications/PaneShift.app
./scripts/package-mas.sh --dry-run                # build & validate universal Mac App Store bundle
node scripts/render-demo-video.mjs                # re-render 1080p 60fps demo video in docs/demo/
swift run PaneShift --render-icon docs/menu-bar-icon.png
```

Version numbers are controlled from a single source of truth in [version.env](version.env). Go-to-market, Mac App Store review notes, and privacy policy live in [docs/GTM.md](docs/GTM.md), [docs/APP_REVIEW_NOTES.md](docs/APP_REVIEW_NOTES.md), and [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md).

Moves are logged locally: `log stream --info --predicate 'subsystem == "local.alexwait.PaneShift"'`.
