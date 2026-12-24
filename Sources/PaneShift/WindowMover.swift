import AppKit
import Foundation
import os
import WindowGeometry

private let log = Logger(subsystem: "local.alexwait.PaneShift", category: "move")

final class WindowMover: @unchecked Sendable {
    private let backend: WindowMovingBackend
    private let workQueue = DispatchQueue(label: "local.alexwait.PaneShift.window-mover", qos: .userInteractive)
    private var lastMove: (pid: pid_t, frame: CGRect, snap: Snap)?

    init(backend: WindowMovingBackend = ShortcutsBridge()) {
        self.backend = backend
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
        act(String(describing: direction)) { frame, screens, remembered in
            Layout.place(window: frame, screens: screens, direction: direction, lastSnap: remembered)
        }
    }

    func maximize(_ direction: Direction? = nil) {
        act(direction.map { String(describing: $0) } ?? "max") { frame, screens, _ in
            Layout.maximize(window: frame, screens: screens, direction: direction)
        }
    }

    private func act(_ label: String, _ plan: @escaping (CGRect, [CGRect], Snap?) -> Placement?) {
        guard let window = WindowInspector.frontmostWindow(), !window.isFullScreen else {
            NSSound.beep()
            return
        }

        let screens = WindowInspector.visibleScreenFrames()
        workQueue.async { [weak self] in
            guard let self else { return }

            let remembered = self.lastMove.flatMap {
                ($0.pid == window.pid && self.isSame($0.frame, window.frame)) ? $0.snap : nil
            }
            guard let placement = plan(window.frame, screens, remembered) else { return }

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
                    NSSound.beep()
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

    private func isSame(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 4 && abs(a.minY - b.minY) <= 4
            && abs(a.width - b.width) <= 4 && abs(a.height - b.height) <= 4
    }
}
