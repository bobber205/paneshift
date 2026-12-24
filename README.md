<p align="center">
  <img src="docs/assets/icon.png" alt="PaneShift app icon" width="108">
</p>

# PaneShift

A fast, native macOS menu-bar window mover and edge snapper built for multi-display workflows — **5 keys, 100% App Sandbox–compliant, zero third-party dependencies, zero network access, zero telemetry.**

*(Formerly `windows-like-windows` · Designed for the Mac App Store.)*

![Menu bar icon](docs/menu-bar-icon.png)

## Default Shortcuts (All Customizable in Preferences `⌘,`)

| Shortcut | What it does |
|---|---|
| `⌥⌘←` | Move the window to the screen on the left. With no screen there, snap it to the left edge. |
| `⌥⌘→` | Move the window to the screen on the right. With no screen there, snap it to the right edge. |
| `⌥⌘F` | Maximize the window on its current screen (press again to toggle-restore its prior frame). |
| `⌃⌥⌘←` | Move the window to the screen on the left and maximize it. |
| `⌃⌥⌘→` | Move the window to the screen on the right and maximize it. |

Pressing `⌥⌘←` or `⌥⌘→` again at the edge cycles widths (`½ → ⅓ → ⅔` by default, configurable in **Preferences → Behavior** along with `Window Gap 0–16 px` and *Snap to screen edge before crossing*).

## Architecture (Mac App Store Sandboxed)

- Runs cleanly inside `com.apple.security.app-sandbox = true` using only Apple's official scripting-target entitlement (`com.apple.security.scripting-targets` → `com.apple.shortcuts.events: ["com.apple.shortcuts.run"]`) — **zero `temporary-exception` entitlements** and **zero Accessibility permissions**.
- Pure layout math lives in `Sources/WindowGeometry` (zero AppKit dependency); window inspection uses sandbox-safe `NSScreen` + `CGWindowListCopyWindowInfo`; moves run via the bundled Apple-signed `Resources/PaneShift Move.shortcut` through `Shortcuts Events`.

## Local Development & Packaging

```sh
swift test                                        # 28 geometry & settings unit tests
scripts/make-signing-cert.sh                      # once, so Automation grant survives local rebuilds
./build.sh install                                # build & install /Applications/PaneShift.app
./scripts/package-mas.sh --dry-run                # build & validate universal Mac App Store bundle
swift run PaneShift --render-icon docs/menu-bar-icon.png
```

Version numbers are controlled from a single source of truth in [version.env](version.env). Mac App Store review documentation lives in [docs/APP_REVIEW_NOTES.md](docs/APP_REVIEW_NOTES.md) and [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md).

Moves are logged locally: `log stream --info --predicate 'subsystem == "local.alexwait.PaneShift"'`.
