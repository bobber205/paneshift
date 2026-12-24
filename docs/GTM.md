# PaneShift — Go-To-Market, Pricing & Mac App Store Plan

## Positioning

**One-liner:**
> **5 keys. Every monitor. Zero bloat.** Native macOS window mover & edge snapper — paid once on the Mac App Store ($2.99), zero subscriptions, zero telemetry, zero third-party dependencies.

**Core Differentiator:**
Rather than competing with Rectangle's 25+ shortcuts or macOS Sequoia's mouse-first tiling, PaneShift owns **5-key multi-monitor keyboard flow**:
- One arrow pair (`⌥⌘←` / `⌥⌘→`) moves windows across displays, preserves snapped widths across monitors, and automatically cycles `½ → ⅓ → ⅔` at the outer edge.
- One keystroke (`⌃⌥⌘←` / `⌃⌥⌘→`) throws and maximizes onto the neighboring display.
- `⌥⌘F` maximizes in place.
- Pure Swift, **0 third-party dependencies**, zero custom updaters, zero telemetry.

---

## Competitive Landscape (Mac App Store & macOS)

| App | Price | Channel | Core Positioning |
|---|---|---|---|
| **macOS Sequoia Native** | Free | Built-in | Basic halves/quarters, awkward `Fn+⌃+Arrow` defaults, no thirds, weak multi-monitor flow |
| **Rectangle** | Free (OSS) | Direct / Brew | Standard free utility; 25+ shortcuts, halves/thirds/quarters |
| **Loop** | Free (OSS) | Direct / Brew | Cursor-centered radial menu + keybinds |
| **BetterSnapTool** | $2.99 once | Mac App Store | Custom drag snap zones + shortcuts (legacy MAS app) |
| **Magnet** | $4.99 once | Mac App Store | Classic simple snapper, up to 6 displays (legacy MAS app) |
| **Rectangle Pro** | $9.99 once | Direct | Multi-app layouts, cursor throw, custom zones |
| **Moom** | $10–$15 once | Direct / MAS | Green zoom button palette + saved multi-window layouts |
| **Swish** | $16 once | Direct | Trackpad / Magic Mouse gesture control |
| **Sash** (`getsash.app`) | $19.99 once | Direct | Windows 11 Snap Assist, Snap Groups, Alt-Tab on macOS |

---

## Distribution Strategy: Mac App Store Exclusive

- **Single channel:** Distributed **exclusively through the Mac App Store**.
- **No external updaters or installers:** No Sparkle, no GitHub Releases auto-updater, no standalone DMG distribution, no Homebrew cask, and no third-party payment/license-key infrastructure. Apple handles discovery, checkout, global VAT/tax, receipts, and automatic updates.

### Pricing ($1.99–$2.99 Once)

Under Apple's Small Business Program (15% commission, no fixed per-transaction fee):

| Mac App Store Price | Apple Commission (15%) | Net Revenue | Positioning |
|---|---|---|---|
| **$2.99** *(recommended)* | $0.45 | **$2.54** | Matches BetterSnapTool ($2.99) and cleanly undercuts Magnet ($4.99) |
| **$1.99** | $0.30 | **$1.69** | Lowest-friction impulse buy; undercuts every paid MAS window manager |

---

## Critical Engineering Constraint: App Sandbox

All Mac App Store apps must enable `com.apple.security.app-sandbox = true`, which blocks cross-app `AXUIElement` calls at the kernel level.

**MAS-Compliant Architecture (proven by *941 Tiles*):**
- Keep all geometry logic in pure Swift (`WindowGeometry/Layout.swift`).
- Replace direct `AXUIElement` window manipulation with a **100% sandbox-compliant Shortcuts / Apple Events bridge** invoking macOS's built-in system Shortcuts actions (`Find Windows`, `Move Window`, `Resize Window`), which run under Apple's own system privileges.
- Validate latency, multi-monitor coordinate handling, and one-time user setup in **PS-007** first before finalizing permissions UI and MAS submission (**PS-008**).
