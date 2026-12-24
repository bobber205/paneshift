<p align="center">
  <img src="docs/assets/icon.png" alt="PaneShift app icon" width="108">
</p>

# PaneShift

A fast, native macOS menu-bar app that glides the focused window across displays and snaps it to screen edges with 5 keyboard shortcuts — zero dependencies, zero telemetry.

*(Formerly `windows-like-windows`.)*

![Menu bar icon](docs/menu-bar-icon.png)

| Shortcut | What it does |
|---|---|
| `⌥⌘←` | Move the window to the screen on the left. With no screen there, snap it to the left edge. |
| `⌥⌘→` | Move the window to the screen on the right. With no screen there, snap it to the right edge. |
| `⌥⌘F` | Maximize the window on the screen it is on. |
| `⌃⌥⌘←` | Move the window to the screen on the left and maximize it. With no screen there, maximize it where it is. |
| `⌃⌥⌘→` | Move the window to the screen on the right and maximize it. With no screen there, maximize it where it is. |

Pressing `⌥⌘←` or `⌥⌘→` again at the edge cycles the width: ½ → ⅓ → ⅔ → ½. A snapped
window keeps its snap when it moves to another screen.

## Install

```sh
scripts/make-signing-cert.sh   # once
./build.sh install
```

The app asks for Accessibility access the first time it runs; it needs that to move other
apps' windows. "Launch at Login" is in its menu.

`make-signing-cert.sh` adds a self-signed code-signing identity to the login keychain. Without
it the app is signed ad hoc, and macOS drops the Accessibility grant on every rebuild.

## Develop

```sh
swift test                                     # layout rules
swift run PaneShift --render-icon docs/menu-bar-icon.png
```

Needs only the Xcode Command Line Tools. The layout rules live in `Sources/WindowGeometry`
and have no AppKit dependency; the app in `Sources/PaneShift` reads the focused
window through the Accessibility API and registers the shortcuts with Carbon hot keys.

Moves are logged: `log stream --info --predicate 'subsystem == "local.alexwait.PaneShift"'`.

## Limits

- The shortcuts are taken system-wide, so browsers no longer see `⌥⌘←` and `⌥⌘→` as previous/next tab, and apps no longer see `⌥⌘F`.
- Full-screen windows are left alone.
- A window that refuses the requested size (a minimum width, a terminal's cell grid) lands as
  close as the app allows.
