# PaneShift — Mac App Store Review Notes & Listing Copy

## Summary
PaneShift is a fast, native macOS menu-bar window snapper and multi-monitor manager built in pure Swift + Metal with **zero third-party dependencies**, **zero network access**, **zero analytics**, and **Data Not Collected**.

## App Sandbox & Shortcuts Bridge Architecture (Guideline 2.4.5)
- PaneShift runs **100% inside the macOS App Sandbox** (`com.apple.security.app-sandbox = true`) with **zero `temporary-exception` entitlements** and **zero `AXUIElement` / Accessibility calls**.
- To move and resize windows safely inside the App Sandbox, PaneShift uses Apple's official scripting-target access group:
  - `com.apple.security.scripting-targets` → `com.apple.shortcuts.events` → `["com.apple.shortcuts.run"]`
- PaneShift computes exact window layouts locally in pure Swift (`WindowGeometry`), reads display/window geometry via sandbox-safe `NSScreen` and `CGWindowListCopyWindowInfo` (no Screen Recording permission required), optionally renders a click-through Metal golden alignment guide when the user holds `⇧ Shift` while dragging, and invokes the bundled Apple-signed `'PaneShift Move'` Shortcut (`Find Windows` with pre-move bounds match + fallback → `Resize Window` → `Move Window` → `Resize Window`) in the background through `Shortcuts Events`.
- No external updaters, external download links, or third-party payment systems exist anywhere in the app.

## How to Test (Step-by-Step for App Review)
1. Launch **PaneShift** (appears in the menu bar and automatically opens **PaneShift Preferences** on first launch if setup is not yet complete).
2. In **Preferences → General** (or the bottom status bar), click **Install Helper Shortcut…** (`Resources/PaneShift Move.shortcut`) and click **Add Shortcut** in the system Shortcuts confirmation sheet.
3. Click **Allow Automation…** and click **Allow** when macOS asks to allow PaneShift to control `Shortcuts Events`. The status indicator automatically updates to green **Shortcuts Ready** within ~1 second.
4. Focus any standard resizable window (e.g., TextEdit, Safari, or Finder) and test the default shortcuts:
   - `⌥⌘←` / `⌥⌘→` — Snap to the left or right edge of the current display and cycle widths (`½ → ⅓ → ⅔`).
   - `⌥⌘↑` / `⌥⌘↓` — Snap to top/bottom half, or slice an already-snapped left/right pane into top/bottom quarters.
   - `⌥⌘F` — Maximize the window on its current display (press again to toggle-restore its previous frame).
   - `⌃⌥⌘←` / `⌃⌥⌘→` — Move the window to the left or right display (preserving its snapped or maximized state).
5. Test **Magnetic Drag-to-Snap**:
   - Drag any window normally — macOS native dragging is untouched.
   - Hold **`⇧ Shift`** while dragging a window near another visible window's edge — a translucent golden liquid-metaball guide and landing preview appear; release to snap flush beside the neighbor.
6. Open **Preferences (`⌘,`)**:
   - **Shortcuts tab:** Click any keycap pill to record a custom shortcut (`Esc` cancels, `Delete` clears); drag the **Window Gap** slider (`0–16 px`) in the footer.
   - **Behavior tab:** Switch **Edge Snap Width Cycle**, **Multi-Monitor Crossing** (*Snap & cycle on current display*, *Snap to screen edge before crossing*, or *Move to next display first*), *Always maximize when moving across displays*, and **Magnetic Drag-to-Snap Overlay** toggle & modifier key (`⇧` / `⌥` / `⌃`).
   - **General tab:** Verify **Launch at Login**, **Show Menu Bar Icon**, and **Shortcuts Bridge** status.

---

## Mac App Store Listing Draft

- **Name:** `PaneShift`
- **Subtitle (≤ 30 chars):** `Window snapper, zero bloat.` *(27 chars)*
- **Category:** Productivity (`public.app-category.productivity`)
- **Price Tier:** **$2.99** one-time *(or **$1.99** launch)* — zero subscriptions, zero in-app purchases
- **Privacy Nutrition Label:** **Data Not Collected**

### Description
> **Clean snapping. Magnetic drag. Zero Accessibility prompts.**
>
> PaneShift is a fast, native macOS window snapper and multi-monitor manager — paid once, with zero subscriptions, zero telemetry, and zero third-party dependencies.
>
> **Effortless Keyboard Snapping & Multi-Monitor Flow**
> • `⌥⌘←` / `⌥⌘→` snaps to either edge of your current screen and cycles `½ → ⅓ → ⅔` on repeated presses
> • `⌥⌘↑` / `⌥⌘↓` snaps top/bottom halves — or slices left/right panes cleanly into Bento quarters
> • `⌃⌥⌘←` / `⌃⌥⌘→` carries windows across displays while keeping their snapped or maximized size intact
> • `⌥⌘F` maximizes in place — press again to restore your previous window size
>
> **Optional `⇧ Shift` + Drag Magnetic Snapping**
> • Normal window dragging stays 100% native macOS with zero interference
> • Hold `⇧ Shift` while dragging near any visible window to reveal a smooth golden metaball guide and snap flush on release
>
> **Crafted Native Preferences**
> • Customize all 7 shortcuts with tactile keycap recording and automatic conflict detection
> • Configurable Window Gap (`0–16 px`) with symmetrical outer margins and inner gutters
> • Choose your preferred width cycle (`½ → ⅓ → ⅔`, `½ → ⅔ → ⅓`, `½ → ¼ → ¾`, or `½ only`) and multi-monitor crossing mode
> • Live interactive display preview that mirrors your connected monitors
>
> **100% Sandboxed, Private & Zero Accessibility Prompts**
> • Runs completely inside the macOS App Sandbox with zero network access and Data Not Collected
> • Never asks you to "Override System Protections" or grant Accessibility access — powered by macOS's built-in Shortcuts engine with one-click setup
>
> Pay once. Own it forever across all your Macs.
