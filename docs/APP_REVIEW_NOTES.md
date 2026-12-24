# PaneShift — Mac App Store Review Notes & Listing Copy

## Summary
PaneShift is a fast, native macOS menu-bar window mover and edge snapper built in pure Swift with **zero third-party dependencies**, **zero network access**, **zero analytics**, and **Data Not Collected**.

## App Sandbox & Shortcuts Bridge Architecture (Guideline 2.4.5)
- PaneShift runs **100% inside the macOS App Sandbox** (`com.apple.security.app-sandbox = true`) with **zero `temporary-exception` entitlements** and **zero `AXUIElement` / Accessibility calls**.
- To move and resize windows safely inside the App Sandbox, PaneShift uses Apple's official scripting-target access group:
  - `com.apple.security.scripting-targets` → `com.apple.shortcuts.events` → `["com.apple.shortcuts.run"]`
- PaneShift computes exact window layouts locally in pure Swift, reads frontmost display/window geometry via sandbox-safe `NSScreen` and `CGWindowListCopyWindowInfo` (no Screen Recording permission required), and invokes the bundled Apple-signed `'PaneShift Move'` Shortcut (`Find Windows` → `Resize Window` → `Move Window` → `Resize Window`) in the background through `Shortcuts Events`.
- No external updaters, external download links, or third-party payment systems exist anywhere in the app.

## How to Test (Step-by-Step for App Review)
1. Launch **PaneShift** (appears in the menu bar and automatically opens **PaneShift Preferences** on first launch because setup is not yet complete).
2. In **Preferences → General** (or the bottom status bar), click **Install Helper Shortcut…** (`Resources/PaneShift Move.shortcut`) and click **Add Shortcut** in the system Shortcuts confirmation sheet.
3. Click **Allow Automation…** and click **Allow** when macOS asks to allow PaneShift to control `Shortcuts Events`. The status indicator automatically updates to green **Shortcuts Ready** within ~1 second.
4. Focus any standard resizable window (e.g., TextEdit, Safari, or Finder) and test the default shortcuts:
   - `⌥⌘←` / `⌥⌘→` — Move the window across connected displays, or snap to the outer edge and cycle widths (`½ → ⅓ → ⅔`).
   - `⌥⌘F` — Maximize the window on its current display (press again to toggle-restore its previous frame).
   - `⌃⌥⌘←` / `⌃⌥⌘→` — Move the window to the neighboring display and maximize it.
5. Open **Preferences (`⌘,`)**:
   - **Shortcuts tab:** Hover any shortcut row to see the live interactive display preview; click any keycap pill to record a custom shortcut (`Esc` cancels, `Delete` clears); drag the **Window Gap** slider (`0–16 px`) in the footer and test snapped windows with symmetrical gaps.
   - **Behavior tab:** Switch **Edge Snap Width Cycle** (`½ → ⅓ → ⅔`, `½ → ¼ → ¾`, etc.), toggle **Multi-Monitor Crossing** (*Move to next display first* vs *Snap to screen edge before crossing*), and verify **Reset Defaults** restores all settings.
   - **General tab:** Verify **Launch at Login**, **Show Menu Bar Icon**, and **Shortcuts Bridge** status.

---

## Mac App Store Listing Draft

- **Name:** `PaneShift`
- **Subtitle (≤ 30 chars):** `5-key multi-monitor snapping.` *(29 chars)*
- **Category:** Productivity (`public.app-category.productivity`)
- **Price Tier:** **$2.99** one-time *(or **$1.99** launch)* — zero subscriptions, zero in-app purchases
- **Privacy Nutrition Label:** **Data Not Collected**

### Description
> **5 keys. Every monitor. Zero bloat.**
>
> PaneShift is a fast, native macOS window mover and edge snapper built for multi-display desks and keyboard-first workflows — paid once, with zero subscriptions, zero telemetry, and zero third-party dependencies.
>
> **Effortless Multi-Monitor Flow**
> • `⌥⌘←` / `⌥⌘→` glides your focused window across displays and snaps it to the outer edge, cycling `½ → ⅓ → ⅔` on repeated presses
> • Keeps your snapped width intact when crossing screens, or switch to Windows-style *Snap to screen edge before crossing*
> • `⌃⌥⌘←` / `⌃⌥⌘→` throws and maximizes onto the neighboring monitor in one keystroke
> • `⌥⌘F` maximizes in place — press again to restore your previous window size
>
> **Crafted Native Preferences**
> • Customize all 5 shortcuts with tactile keycap recording and automatic conflict detection
> • Configurable Window Gap (`0–16 px`) with symmetrical outer margins and inner gutters
> • Choose your preferred width cycle (`½ → ⅓ → ⅔`, `½ → ⅔ → ⅓`, `½ → ¼ → ¾`, or `½ only`)
> • Live interactive display preview that mirrors your connected monitors
>
> **100% Local, Sandboxed & Private**
> • Runs completely inside the macOS App Sandbox with zero network access and Data Not Collected
> • Uses macOS's built-in Shortcuts engine (one-click bundled setup) — no Accessibility permission required
>
> Pay once. Own it forever across all your Macs.
