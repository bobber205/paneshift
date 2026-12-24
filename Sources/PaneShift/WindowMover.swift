import AppKit
import Foundation
import os
import WindowGeometry

private let log = Logger(subsystem: "local.alexwait.PaneShift", category: "move")

final class WindowMover: @unchecked Sendable {
    private let backend: WindowMovingBackend
    private let workQueue = DispatchQueue(label: "local.alexwait.PaneShift.window-mover", qos: .userInteractive)
    private var lastMove: (pid: pid_t, frame: CGRect, snap: Snap)?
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

    func maximize(_ direction: Direction? = nil) {
        act(direction.map { String(describing: $0) } ?? "max") { [weak self] window, screens, _, currentSettings in
            let options = LayoutOptions(settings: currentSettings)
            guard let placement = Layout.maximize(
                window: window.frame,
                screens: screens,
                direction: direction,
                options: options
            ) else { return nil }

            // Optional toggle-restore: pressing Maximize in place on an already-maximized window
            // restores its saved pre-maximize frame.
            if direction == nil,
               currentSettings.maximizeRestoresPreviousFrame,
               let self,
               self.isApproximatelySame(window.frame, placement.frame, tolerance: 12),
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

    private func act(
        _ label: String,
        _ plan: @escaping (FrontmostWindow, [CGRect], Snap?, PaneShiftSettings) -> Placement?
    ) {
        let front = WindowInspector.frontmostWindow()
        let screens = WindowInspector.visibleScreenFrames()

        workQueue.async { [weak self] in
            guard let self else { return }
            let currentSettings = self.settings

            guard let window = front, !window.isFullScreen else {
                self.beepIfEnabled(currentSettings)
                return
            }

            let remembered = self.lastMove.flatMap {
                ($0.pid == window.pid && self.isApproximatelySame($0.frame, window.frame, tolerance: 4)) ? $0.snap : nil
            }
            guard let placement = plan(window, screens, remembered, currentSettings) else { return }

            switch self.backend.move(appName: window.ownerName, to: placement.frame) {
            case .success(let elapsed):
                let landed = WindowInspector.topWindow(forPID: window.pid, fallbackOwnerName: window.ownerName)?.frame
                log.info("\(label, privacy: .public): \(window.ownerName, privacy: .public) \(window.frame.debugDescription, privacy: .public) -> asked \(placement.frame.debugDescription, privacy: .public), landed \(landed.debugDescription, privacy: .public) (\(Int(elapsed * 1000), privacy: .public)ms)")

                if let snap = placement.snap {
                    self.lastMove = (window.pid, landed ?? placement.frame, snap)
                } else {
                    self.lastMove = nil
                }

            case .failure(let error):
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
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }
}
