import AppKit
import Foundation
import os
import WindowGeometry

private let log = Logger(subsystem: "local.alexwait.PaneShift", category: "move")

final class WindowMover: @unchecked Sendable {
    let backend: WindowMovingBackend
    private let workQueue = DispatchQueue(label: "local.alexwait.PaneShift.window-mover", qos: .userInteractive)
    private var lastSnaps: [Int: (frame: CGRect, snap: Snap)] = [:]
    private var preMaximizeFrames: [Int: CGRect] = [:]
    private var settings: PaneShiftSettings

    init(backend: WindowMovingBackend = ShortcutsBridge(), settings: PaneShiftSettings = .defaults) {
        self.backend = backend
        self.settings = settings
    }

    func updateSettings(_ newSettings: PaneShiftSettings) {
        workQueue.async { [weak self] in
            self?.settings = newSettings
        }
    }

    var bridgeStatus: BridgeStatus {
        backend.status(promptIfNeeded: false)
    }

    func requestAutomationPermission() -> BridgeStatus {
        backend.status(promptIfNeeded: true)
    }

    @discardableResult
    func installHelperShortcut() -> Bool {
        backend.installHelperShortcut()
    }

    func openAutomationSettings() {
        backend.openAutomationSettings()
    }

    func move(_ direction: Direction) {
        act(String(describing: direction)) { window, screens, remembered, currentSettings in
            let options = LayoutOptions(settings: currentSettings)
            return Layout.place(
                window: window.frame,
                screens: screens,
                direction: direction,
                lastSnap: remembered,
                options: options
            )
        }
    }

    func snapVertical(_ edge: VerticalEdge) {
        act("vertical-\(edge)") { window, screens, remembered, currentSettings in
            let options = LayoutOptions(settings: currentSettings)
            return Layout.placeVertical(
                window: window.frame,
                screens: screens,
                edge: edge,
                lastSnap: remembered,
                options: options
            )
        }
    }

    func moveDisplay(_ direction: Direction) {
        act("display-\(direction)") { window, screens, remembered, currentSettings in
            let options = LayoutOptions(settings: currentSettings)
            return Layout.moveDisplay(
                window: window.frame,
                screens: screens,
                direction: direction,
                lastSnap: remembered,
                options: options
            )
        }
    }

    func maximize(_ direction: Direction? = nil) {
        act(direction.map { "max-\($0)" } ?? "max") { [weak self] window, screens, _, currentSettings in
            let options = LayoutOptions(settings: currentSettings)
            guard let placement = Layout.maximize(
                window: window.frame,
                screens: screens,
                direction: direction,
                options: options
            ) else { return nil }

            if direction == nil,
               currentSettings.maximizeRestoresPreviousFrame,
               let self,
               self.isApproximatelySame(window.frame, placement.frame, tolerance: 24),
               let previous = self.preMaximizeFrames.removeValue(forKey: window.windowNumber)
            {
                return Placement(frame: previous, snap: nil)
            }

            if direction == nil {
                self?.preMaximizeFrames[window.windowNumber] = window.frame
            } else {
                self?.preMaximizeFrames.removeValue(forKey: window.windowNumber)
            }
            return placement
        }
    }

    /// Executes an explicit batch of sandboxed moves (used by `⇧`-drag magnetic fusion on drop).
    func executeBatch(
        _ moves: [(appName: String, sourceFrame: CGRect, targetFrame: CGRect)],
        completion: (@Sendable (Bool) -> Void)? = nil
    ) {
        guard !moves.isEmpty else {
            completion?(true)
            return
        }
        workQueue.async { [weak self] in
            guard let self else {
                completion?(false)
                return
            }
            let currentSettings = self.settings
            var allOK = true
            for item in moves {
                switch self.backend.move(appName: item.appName, to: item.targetFrame, sourceFrame: item.sourceFrame) {
                case .success(let elapsed):
                    log.info("magnetic-snap: \(item.appName, privacy: .public) -> \(item.targetFrame.debugDescription, privacy: .public) (\(Int(elapsed * 1000), privacy: .public)ms)")
                case .failure(let error):
                    allOK = false
                    self.handleFailure(label: "magnetic-snap", error: error, settings: currentSettings)
                    break
                }
            }
            completion?(allOK)
        }
    }

    private func act(
        _ label: String,
        _ plan: @escaping (FrontmostWindow, [CGRect], Snap?, PaneShiftSettings) -> Placement?
    ) {
        // Inspect window & screens serially inside `workQueue` so rapid repeated presses
        // (e.g. ½ → ⅓ → ⅔) always observe the post-move frame instead of stale pre-move state.
        workQueue.async { [weak self] in
            guard let self else { return }
            let currentSettings = self.settings

            let (front, screens): (FrontmostWindow?, [CGRect]) = DispatchQueue.main.sync {
                (WindowInspector.frontmostWindow(), WindowInspector.visibleScreenFrames())
            }

            guard let window = front, !window.isFullScreen else {
                self.beepIfEnabled(currentSettings)
                return
            }

            let remembered = self.lastSnaps[window.windowNumber].flatMap {
                self.isApproximatelySame($0.frame, window.frame, tolerance: 14) ? $0.snap : nil
            }
            guard let placement = plan(window, screens, remembered, currentSettings) else {
                self.beepIfEnabled(currentSettings)
                return
            }

            switch self.backend.move(appName: window.ownerName, to: placement.frame, sourceFrame: window.frame) {
            case .success(let elapsed):
                let landed = WindowInspector.topWindow(forPID: window.pid, fallbackOwnerName: window.ownerName)?.frame
                    ?? placement.frame
                log.info("\(label, privacy: .public): \(window.ownerName, privacy: .public) [#\(window.windowNumber, privacy: .public)] -> \(landed.debugDescription, privacy: .public) (\(Int(elapsed * 1000), privacy: .public)ms)")

                if let snap = placement.snap {
                    self.lastSnaps[window.windowNumber] = (landed, snap)
                } else {
                    self.lastSnaps.removeValue(forKey: window.windowNumber)
                }

            case .failure(let error):
                self.handleFailure(label: label, error: error, settings: currentSettings)
            }
        }
    }

    private func handleFailure(label: String, error: BridgeError, settings currentSettings: PaneShiftSettings) {
        log.error("\(label, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        DispatchQueue.main.async {
            if currentSettings.playBeepOnUnavailableMove {
                NSSound.beep()
            }
            switch error {
            case .shortcutNotInstalled:
                _ = self.backend.installHelperShortcut()
            case .automationDenied:
                self.backend.openAutomationSettings()
            case .encodingFailed, .executionFailed:
                break
            }
        }
    }

    private func beepIfEnabled(_ currentSettings: PaneShiftSettings) {
        guard currentSettings.playBeepOnUnavailableMove else { return }
        DispatchQueue.main.async {
            NSSound.beep()
        }
    }

    private func isApproximatelySame(_ a: CGRect, _ b: CGRect, tolerance: CGFloat) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= max(tolerance, 28)
    }
}
