# PaneShift — Go-To-Market, Pricing & Mac App Store Plan

## Positioning

**One-liner:**
> **Clean snapping. Magnetic drag. Zero Accessibility prompts.** Native macOS window snapper & multi-monitor manager — paid once on the Mac App Store ($2.99), 100% App Sandbox–compliant, zero subscriptions, zero telemetry, zero third-party dependencies.

**Core Differentiators:**
1. **Zero "Override System Protections" Fear (Massive macOS 27+ Moat):**
   - On modern macOS, every Accessibility-based window manager (Rectangle, Magnet, BetterSnapTool, Moom, Swish, Sash) forces users through Apple's alarming *"System & App Protection Override — Your Mac will not be able to keep your data private and secure"* dialog.
   - PaneShift runs **100% inside the macOS App Sandbox** with **zero Accessibility permissions** and **zero Screen Recording permissions** — using only Apple's official `Shortcuts Events` scripting target and a one-click bundled Apple-signed helper shortcut.
2. **Clean 7-Key Multi-Monitor & Quarter Keyboard Flow:**
   - `⌥⌘←` / `⌥⌘→` snaps and cycles `½ → ⅓ → ⅔` on the **current** display (every edge of every monitor works directly — including inner edges between dual displays; optional *Snap edge before crossing* and *Move display first* modes in Preferences).
   - `⌥⌘↑` / `⌥⌘↓` snaps Top/Bottom half — or slices an already-snapped left/right pane into crisp Top/Bottom **quarters** for 3-pane Bento workspaces.
   - `⌃⌥⌘←` / `⌃⌥⌘→` carries windows across displays while preserving snapped or maximized state (with an optional *Always maximize on cross-display* toggle).
   - `⌥⌘F` maximizes in place and toggle-restores the prior frame on a second press.
3. **`⇧ Shift` + Drag Magnetic Snap (60 FPS Metal Metaball Guide):**
   - Plain unmodified dragging stays 100% native macOS with zero interference.
   - Holding **`⇧ Shift`** (configurable to `⌥` or `⌃`) while dragging activates front-to-back occlusion culling and renders a 60 FPS warm-golden Metal smooth-min (`smin`) liquid-metaball bridge + destination ghost preview, snapping flush beside any visible window on drop.
4. **Zero Bloat:** Pure Swift + Metal, **0 third-party dependencies**, zero custom updaters, zero network access, **Data Not Collected**.

---

## Competitive Landscape (Mac App Store & macOS)

| App | Price | Channel | Permissions Required | Core Positioning |
|---|---|---|---|---|
| **macOS Native Tiling** | Free | Built-in | None | Basic halves/quarters, awkward `Fn+⌃+Arrow` defaults, no thirds, weak multi-monitor flow |
| **Rectangle** | Free (OSS) | Direct / Brew | Full Accessibility | Standard free utility; 25+ shortcuts, halves/thirds/quarters |
| **Loop** | Free (OSS) | Direct / Brew | Full Accessibility | Cursor-centered radial menu + keybinds |
| **BetterSnapTool** | $2.99 once | Mac App Store | Full Accessibility | Custom drag snap zones + shortcuts (legacy MAS app) |
| **Magnet** | $4.99 once | Mac App Store | Full Accessibility | Classic simple snapper, up to 6 displays (legacy MAS app) |
| **Rectangle Pro** | $9.99 once | Direct | Full Accessibility | Multi-app layouts, cursor throw, custom zones |
| **Moom** | $10–$15 once | Direct / MAS | Full Accessibility | Green zoom button palette + saved multi-window layouts |
| **Swish** | $16 once | Direct | Full Accessibility | Trackpad / Magic Mouse gesture control |
| **Sash** (`getsash.app`) | $19.99 once | Direct | Full Accessibility | Windows 11 Snap Assist, Snap Groups, Alt-Tab on macOS |
| **PaneShift** | **$2.99 once** | **Mac App Store** | **Zero Accessibility** *(App Sandbox + Shortcuts)* | **Clean 7-key snapping (½·⅓·⅔ + quarters + multi-display) + `⇧`-drag golden metaball snap** |

---

## Distribution Strategy: Mac App Store Exclusive

- **Single channel:** Distributed **exclusively through the Mac App Store**.
- **No external updaters or installers:** No Sparkle, no standalone DMG distribution, no third-party payment/license-key infrastructure. Apple handles discovery, checkout, global VAT/sales tax, receipts, and automatic updates.

### Why MAS Sandbox Over Direct (`AXUIElement`)?
We prototyped a full Direct Developer ID (`AXUIElement` + `AXObserver`) edition on branch `feat/ax-magnetic-groups` with ~2 ms moves, live 120 Hz coupled divider resizing, and synchronized group minimize. While technically slick, it required:
- Dropping the Mac App Store channel (adding Merchant-of-Record billing, license keys, notarized DMGs, and Sparkle auto-updates), and
- Asking every buyer to click **"Override System Protections"** in macOS 27's intimidating Accessibility sheet.

Keeping **`main` 100% MAS-sandboxed** — and porting over all MAS-safe upgrades (inner-edge snapping, quarters, serialized `WindowMover`, bounds-filtered `PaneShift Move.shortcut`, and 60 FPS `⇧`-drag Metal metaball snap) — gives a far cleaner conversion funnel and a clear privacy moat on the Mac App Store. *(The `feat/ax-magnetic-groups` branch stays archived in git if we ever decide to launch a separate Direct "Pro" companion later.)*

### Pricing Analysis (Updated for Current Feature Set & Zero-Accessibility Moat)

With **7-key snapping (½ · ⅓ · ⅔ + quarters + multi-display carry)**, **`⇧ Shift` + Drag 60 FPS Metal metaball snapping**, and the **Zero Accessibility / Zero "Override System Protections" moat**, PaneShift sits above basic legacy snappers (BetterSnapTool $2.99) and competes directly with **Magnet ($4.99 MAS)** while undercutting Direct Pro tools (**Rectangle Pro $9.99**, **Moom 4 $15**, **Swish $16**, **Sash $19.99**).

#### 1. Paid-Upfront Tiers (Apple Small Business Program — 15% Commission, $0 Fixed Fee)

| MAS Price | Apple Cut (15%) | Net / Sale | Sales to $1,000 Net | Strategic Positioning |
|---|---|---|---|---|
| **$2.99** *(launch promo)* | $0.45 | **$2.54** | 394 | Lowest-friction launch price; matches BetterSnapTool ($2.99) and undercuts Magnet ($4.99) by 40% to accelerate initial ratings/reviews. |
| **$3.99** *(recommended steady-state)* | $0.60 | **$3.39** | 295 | **+33% net/sale vs. $2.99** while still undercutting Magnet by $1. Signals crafted native polish rather than bargain-bin utility. |
| **$4.99** *(Magnet parity)* | $0.75 | **$4.24** | 236 | **+67% net/sale vs. $2.99**; matches Magnet directly while winning on Zero Accessibility + `⇧`-drag golden metaball snap + thirds/quarters. |

#### 2. Paid Upfront vs. Freemium (Free Core + $4.99 One-Time StoreKit 2 IAP)

| Model | Pros | Cons |
|---|---|---|
| **Paid Upfront ($2.99 launch → $3.99)** | Ships immediately with zero StoreKit code; simplest listing ("Paid once, no IAPs"); highest trust on Reddit/HN. | No free try-before-you-buy for the Shortcuts helper setup; lower raw download volume → slower MAS search-rank climb. |
| **Freemium (Free basic halves/max + $4.99 One-Time IAP)** | Eliminates pre-purchase hesitation around the Shortcuts setup; 5–10× more installs & reviews (major MAS ASO lift); near-zero refunds. | Adds native StoreKit 2 IAP & restore-purchases UI (~1 day engineering); slightly less minimalist than "pay once upfront." |

#### 3. Recommended Phased Pricing Playbook
1. **v1.0 Launch — Paid Upfront at $2.99 (Introductory Launch Price):** Ship cleanly with zero IAP complexity, build Wait Workshop / Reddit / X momentum, and gather initial App Store reviews quickly.
2. **v1.1 Steady-State — Step Up to $3.99 (or $4.99):** Once 10–15+ strong reviews are live, move from the $2.99 launch tier to **$3.99** (33% higher margin per sale while staying under Magnet's $4.99).
3. **v1.2 Optional Scale Test — Freemium + $4.99 One-Time Pro Unlock:** If organic MAS search discovery becomes the bottleneck, switch to Free core (`⌥⌘←/→` halves, `⌥⌘F` maximize, `⌃⌥⌘←/→` cross-display) + **$4.99 one-time StoreKit 2 Pro unlock** (thirds/quarters, custom gaps, `⇧`-drag golden metaball snap) — automatically grandfathering all v1.0/v1.1 paid buyers via `AppTransaction.originalAppVersion`.

---

## MAS-Compliant Architecture (Verified on `main`)

- **App Sandbox:** `com.apple.security.app-sandbox = true` with zero `temporary-exception` entitlements and zero `AXUIElement` / Screen Recording calls.
- **Pure Geometry Engine:** `Sources/WindowGeometry` (`Layout.swift`, `GroupLayout.swift`, `PreferencesModel.swift`, `SandboxModels.swift`) — 37 unit tests, zero AppKit dependency.
- **Sandboxed Window Inspection & Metal Overlay:** Reads display/window geometry via `NSScreen` + `CGWindowListCopyWindowInfo`, performs front-to-back visible-edge occlusion culling, and renders the 60 FPS golden SDF metaball bridge via click-through `MTKView` (`GroupOverlayWindow.swift`).
- **Bounds-Filtered Helper Shortcut:** Invokes bundled Apple-signed `Resources/PaneShift Move.shortcut` via `com.apple.shortcuts.events` (`com.apple.shortcuts.run`), passing pre-move `(ox, oy, ow, oh)` bounds so `Find Windows` skips `layer = 3` floating overlays and disambiguates multi-window apps, with automatic fallback to topmost visible window.

---

## Launch & Storefront Assets

- **Social / Share Poster (1920×1080 PNG, 30-second pitch):**
  - [docs/demo/paneshift-poster.png](demo/paneshift-poster.png) (819 KB — ready for X, Reddit, Product Hunt, and Wait Workshop)
  - Reproducible via `node scripts/render-poster.mjs` ([scripts/demo/poster.html](../scripts/demo/poster.html)).
- **Demo Video (1080p, 60 FPS, 20s, 100% MAS-accurate):**
  - [docs/demo/paneshift-demo.mp4](demo/paneshift-demo.mp4) (5.4 MB — Mac App Store App Preview / social / QuickTime)
  - [docs/demo/paneshift-demo.webm](demo/paneshift-demo.webm) (4.8 MB — Wait Workshop web embed)
  - [docs/demo/paneshift-demo-poster.png](demo/paneshift-demo-poster.png) (1920×1080 hero poster)
  - Reproducible via `node scripts/render-demo-video.mjs` ([scripts/demo/demo-scene.html](../scripts/demo/demo-scene.html)).
- **App Review & Listing Copy:** [docs/APP_REVIEW_NOTES.md](APP_REVIEW_NOTES.md) and [docs/PRIVACY_POLICY.md](PRIVACY_POLICY.md).
- **MAS Validation:** `./scripts/package-mas.sh --dry-run` (universal `arm64 + x86_64` bundle verified green).
