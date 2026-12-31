import AppKit
import Foundation
import os
import WindowGeometry

private let snapLog = Logger(subsystem: "local.alexwait.PaneShift", category: "magnetic-snap")

/// 100% App Sandbox–compliant `⇧ Shift` + Drag magnetic window snapper.
/// Uses only `CGWindowListCopyWindowInfo`, passive global mouse/modifier monitors,
/// a click-through Metal SDF golden metaball overlay, and `WindowMover` (`ShortcutsBridge`).
/// Plain unmodified dragging stays 100% native macOS with zero interference.
@MainActor
final class MagneticSnapController {
    private let mover: WindowMover
    private let overlay = GroupOverlayCoordinator()
    private var settings: PaneShiftSettings = .defaults

    private var globalMouseMonitor: Any?
    private var globalFlagsMonitor: Any?
    private var dragTimer: Timer?

    private var isMouseDown = false
    private var mouseDownSnapshot: [Int: ObservedWindow] = [:]
    private var latestObservedByID: [Int: ObservedWindow] = [:]
    private var draggedWindowNumber: Int?
    private var activeCandidate: FuseCandidate?

    init(mover: WindowMover) {
        self.mover = mover
    }

    func start(settings: PaneShiftSettings) {
        self.settings = settings
        stop()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            let type = event.type
            let flags = event.modifierFlags
            Task { @MainActor [weak self] in
                self?.handleGlobalMouse(type: type, modifierFlags: flags)
            }
        }

        globalFlagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let flags = event.modifierFlags
            Task { @MainActor [weak self] in
                self?.handleFlagsChanged(flags)
            }
        }
    }

    func stop() {
        if let m = globalMouseMonitor { NSEvent.removeMonitor(m); globalMouseMonitor = nil }
        if let m = globalFlagsMonitor { NSEvent.removeMonitor(m); globalFlagsMonitor = nil }
        dragTimer?.invalidate()
        dragTimer = nil
        overlay.clear()
    }

    func updateSettings(_ newSettings: PaneShiftSettings) {
        settings = newSettings
        if !newSettings.magneticSnapEnabled {
            dragTimer?.invalidate()
            dragTimer = nil
            activeCandidate = nil
            overlay.clear()
        }
    }

    // MARK: - Passive Modifier-Gated Drag Lifecycle

    private func isFuseModifierActive(_ flags: NSEvent.ModifierFlags) -> Bool {
        switch settings.fuseDragModifier {
        case .shift: return flags.contains(.shift)
        case .option: return flags.contains(.option)
        case .control: return flags.contains(.control)
        }
    }

    private func handleGlobalMouse(type: NSEvent.EventType, modifierFlags: NSEvent.ModifierFlags) {
        guard settings.magneticSnapEnabled else { return }

        switch type {
        case .leftMouseDown:
            isMouseDown = true
            draggedWindowNumber = nil
            activeCandidate = nil
            let snap = WindowInspector.observedWindows()
            mouseDownSnapshot = Dictionary(uniqueKeysWithValues: snap.map { ($0.windowNumber, $0) })
            latestObservedByID = mouseDownSnapshot

            if isFuseModifierActive(modifierFlags) {
                startDragPolling()
            }

        case .leftMouseDragged:
            guard isMouseDown else { return }
            if isFuseModifierActive(modifierFlags) {
                startDragPolling()
                pollFuseDrag()
            } else if activeCandidate != nil {
                activeCandidate = nil
                overlay.clear()
            }

        case .leftMouseUp:
            endGlobalDrag()

        default:
            break
        }
    }

    private func handleFlagsChanged(_ flags: NSEvent.ModifierFlags) {
        guard isMouseDown, settings.magneticSnapEnabled else { return }
        if isFuseModifierActive(flags) {
            startDragPolling()
            pollFuseDrag()
        } else {
            dragTimer?.invalidate()
            dragTimer = nil
            if activeCandidate != nil {
                activeCandidate = nil
                overlay.clear()
            }
        }
    }

    private func startDragPolling() {
        guard dragTimer == nil else { return }
        dragTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pollFuseDrag()
            }
        }
    }

    private func pollFuseDrag() {
        guard isMouseDown else { return }
        if (NSEvent.pressedMouseButtons & 1) == 0 {
            endGlobalDrag()
            return
        }
        guard isFuseModifierActive(NSEvent.modifierFlags) else {
            if activeCandidate != nil {
                activeCandidate = nil
                overlay.clear()
            }
            return
        }

        let metrics = WindowInspector.screenMetrics()
        let screens = metrics.map(\.visibleFrame)
        let observed = WindowInspector.observedWindows(screens: metrics)
        let byID = Dictionary(uniqueKeysWithValues: observed.map { ($0.windowNumber, $0) })
        latestObservedByID = byID

        if draggedWindowNumber == nil {
            for win in observed {
                guard let old = mouseDownSnapshot[win.windowNumber] else { continue }
                let dx = abs(win.frame.minX - old.frame.minX)
                let dy = abs(win.frame.minY - old.frame.minY)
                let dw = abs(win.frame.width - old.frame.width)
                let dh = abs(win.frame.height - old.frame.height)
                if (dx > 2 || dy > 2) && dw <= 2 && dh <= 2 {
                    draggedWindowNumber = win.windowNumber
                    break
                }
            }
        }

        guard let draggedID = draggedWindowNumber, let dragged = byID[draggedID] else { return }
        guard let screenIdx = Layout.screenIndex(for: dragged.frame, in: screens) else { return }
        let screen = screens[screenIdx]
        let pointer = WindowInspector.quartzMouseLocation()
        let gap = CGFloat(settings.windowGap)

        let candidate = GroupFusionEngine.findFuseCandidate(
            dragged: dragged,
            pointer: pointer,
            zOrderedWindows: observed,
            existingGroups: [],
            screenVisible: screen,
            gap: gap
        )
        activeCandidate = candidate

        guard let candidate, let anchor = byID[candidate.anchorWindowNumber] else {
            overlay.clear()
            return
        }

        let p = Float(candidate.proximity)
        let scene = GroupOverlayScene(
            rects: [dragged.frame, anchor.frame],
            smoothK: 10.0 + 36.0 * pow(p, 0.72),
            alpha: 0.48 + 0.50 * pow(p, 0.55),
            emphasis: 0.50 + 0.50 * p,
            proposedGhostRect: candidate.proposedDraggedFrame,
            proposedGhostAlpha: 0.40 + 0.45 * p
        )
        overlay.render(scene: scene)
    }

    private func endGlobalDrag() {
        dragTimer?.invalidate()
        dragTimer = nil

        let candidate = activeCandidate
        let byID = latestObservedByID
        let wasModifierHeld = isFuseModifierActive(NSEvent.modifierFlags)

        isMouseDown = false
        draggedWindowNumber = nil
        activeCandidate = nil
        mouseDownSnapshot = [:]
        latestObservedByID = [:]

        guard let candidate, wasModifierHeld else {
            overlay.clear()
            return
        }

        // Only move panes whose frame actually changed (> 2pt) to keep Shortcuts execution snappy.
        var batch: [(appName: String, sourceFrame: CGRect, targetFrame: CGRect)] = []
        let orderedPaneIDs = [candidate.draggedWindowNumber, candidate.anchorWindowNumber]
        for wid in orderedPaneIDs {
            guard let win = byID[wid], let target = candidate.resultingFrames[wid] else { continue }
            let moved = abs(win.frame.minX - target.minX) > 2
                || abs(win.frame.minY - target.minY) > 2
                || abs(win.frame.width - target.width) > 2
                || abs(win.frame.height - target.height) > 2
            if moved {
                batch.append((appName: win.ownerName, sourceFrame: win.frame, targetFrame: target))
            }
        }

        let pulseFrames = Array(candidate.resultingFrames.values)
        overlay.playWeldPulse(rects: pulseFrames)

        guard !batch.isEmpty else { return }
        snapLog.info("Executing MAS-safe magnetic snap (\(batch.count, privacy: .public) window(s))")
        mover.executeBatch(batch) { [weak self] ok in
            guard ok else { return }
            Task { @MainActor [weak self] in
                self?.overlay.playWeldPulse(rects: pulseFrames)
            }
        }
    }
}
