# PaneShift — Go-To-Market, Pricing & Competitive Research

## Positioning

**One-liner:**
> **5 keys. Every monitor. Zero bloat.** Native macOS window mover & edge snapper — pure Swift, zero third-party dependencies, zero telemetry, paid once.

**Core Differentiator:**
Rather than competing with Rectangle's 25+ shortcuts or macOS Sequoia's basic mouse-first tiling, PaneShift owns the **multi-monitor keyboard flow**:
- One arrow pair (`⌥⌘←` / `⌥⌘→`) moves windows across displays, preserves snapped widths when crossing monitors, and automatically cycles `½ → ⅓ → ⅔` at the outer edge.
- One keystroke (`⌃⌥⌘←` / `⌃⌥⌘→`) throws and maximizes onto the neighboring display.
- `⌥⌘F` maximizes in place.
- Pure Swift (`AppKit` + `Carbon` + `AXUIElement`), 0 SwiftPM dependencies, tiny memory footprint.

---

## Competitive Landscape (Post-macOS Sequoia)

| App | Price | Distribution | Core Positioning |
|---|---|---|---|
| **macOS Sequoia Native** | Free | Built-in | Basic halves/quarters, awkward `Fn+⌃+Arrow` defaults, no thirds, weak multi-monitor flow |
| **Rectangle** | Free (OSS) | Direct / Homebrew | Standard free utility; 25+ shortcuts, halves/thirds/quarters |
| **Loop** | Free (OSS) | Direct / Homebrew | Cursor-centered radial menu + keybinds |
| **BetterSnapTool** | $2.99 once | Mac App Store | Custom drag snap zones + shortcuts (legacy MAS app) |
| **Magnet** | $4.99 once | Mac App Store | Classic simple snapper, up to 6 displays (legacy MAS app) |
| **Rectangle Pro** | $9.99 once | Direct | Multi-app layouts, cursor throw, custom zones |
| **Lasso** | $9.99 ($4.99 promo) | Direct | Interactive click-and-drag grid overlay |
| **Moom** | $10–$15 once | Direct / MAS | Green zoom button palette + saved multi-window layouts |
| **Swish** | $16 once | Direct | Trackpad / Magic Mouse gesture control |
| **Sash** (`getsash.app`) | $19.99 once (free basic tier) | Direct | Windows 11 Snap Assist, Snap Groups, Alt-Tab on macOS |

---

## Distribution Channel: Direct (Not Mac App Store)

- Moving other apps' windows requires macOS Accessibility (`AXUIElement`).
- Apple's mandatory Mac App Store Sandbox blocks `AXUIElement` cross-app window control; new window manager submissions using Accessibility are rejected (Magnet and BetterSnapTool are legacy exceptions).
- **Recommended path:** Direct distribution via Developer ID–signed and notarized `.dmg`, sold through **Lemon Squeezy** or **Paddle** (Merchant of Record handles global VAT/sales tax) with a 14-day free trial (plus optional Homebrew cask for discovery).

---

## Pricing Strategy (< $5)

| Price Point | Lemon Squeezy / Paddle Fee (`5% + $0.50`) | Effective Fee | Net Revenue |
|---|---|---|---|
| **$4.99** | $0.75 | 15.0% | **$4.24** |
| **$3.99** | $0.70 | 17.5% | **$3.29** |
| **$2.99** | $0.65 | 21.7% | **$2.34** |

*(Avoid Gumroad under $5: `10% + $0.50` plus card processing exceeds 30%.)*

**Recommendation:**
- **$3.99 once** (undercuts Magnet's $4.99 while preserving healthy margin), **or**
- **$4.99 regular / $2.99 launch week** for an introductory hook on `r/macapps` and *Show HN*.

---

## Product Polish Required to Convert at $3.99–$4.99

To justify paying over free Rectangle / macOS Sequoia:
1. **Crafted Preferences Window (`⌘,`)** — Customizable shortcuts with tactile keycap recorder, live visual multi-monitor snap preview, Accessibility status pill, and Launch at Login toggle.
2. **Smart Behavior Options** — Optional window gap (0–16 px), customizable width cycle (`½ → ⅓ → ⅔`, `½ → ⅔ → ⅓`, etc.), optional "snap before crossing monitors" mode.
3. **Polished Brand & Icons** — Distinctive native macOS app icon + crisp menu bar template icon.
4. **Effortless Updates & Licensing** — Signed/notarized DMG, Sparkle or lightweight version check, offline-friendly license key activation.
