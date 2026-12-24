import AppKit
import ApplicationServices
import os
import WindowGeometry

private let log = Logger(subsystem: "local.alexwait.PaneShift", category: "move")

enum AccessibilityAccess {
    static var isGranted: Bool { AXIsProcessTrusted() }

    static func prompt() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }
}

final class WindowMover {
    private var lastMove: (frame: CGRect, snap: Snap)?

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

    private func act(_ label: String, _ plan: (CGRect, [CGRect], Snap?) -> Placement?) {
        guard AccessibilityAccess.isGranted else {
            AccessibilityAccess.prompt()
            return
        }
        guard let window = focusedWindow(),
              !isFullScreen(window),
              let frame = frame(of: window)
        else {
            NSSound.beep()
            return
        }

        let remembered = lastMove.flatMap { isSame($0.frame, frame) ? $0.snap : nil }
        guard let placement = plan(frame, visibleScreenFrames(), remembered) else { return }

        let landed = apply(placement.frame, to: window)
        log.info("\(label, privacy: .public): \(frame.debugDescription, privacy: .public) -> asked \(placement.frame.debugDescription, privacy: .public), landed \(landed.debugDescription, privacy: .public)")

        if let snap = placement.snap, let landed {
            lastMove = (landed, snap)
        } else {
            lastMove = nil
        }
    }

    /// Screen visible frames in the Accessibility coordinate space: origin at the
    /// top left of the primary screen, y growing downward.
    private func visibleScreenFrames() -> [CGRect] {
        guard let primaryHeight = NSScreen.screens.first?.frame.height else { return [] }
        return NSScreen.screens.map { screen in
            let visible = screen.visibleFrame
            return CGRect(
                x: visible.minX,
                y: primaryHeight - visible.maxY,
                width: visible.width,
                height: visible.height
            )
        }
    }

    private func focusedWindow() -> AXUIElement? {
        guard let app = focusedApplication() else { return nil }
        return element(app, kAXFocusedWindowAttribute) ?? element(app, kAXMainWindowAttribute)
    }

    private func focusedApplication() -> AXUIElement? {
        if let app = element(AXUIElementCreateSystemWide(), kAXFocusedApplicationAttribute) {
            return app
        }
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        return AXUIElementCreateApplication(pid)
    }

    private func isFullScreen(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &value) == .success else {
            return false
        }
        return (value as? Bool) ?? false
    }

    private func frame(of window: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard let position = axValue(window, kAXPositionAttribute),
              let dimensions = axValue(window, kAXSizeAttribute),
              AXValueGetValue(position, .cgPoint, &origin),
              AXValueGetValue(dimensions, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    /// Size is limited by the screen the window is on, so it is set on both sides
    /// of the move. Some apps settle late, so the result is checked and retried.
    @discardableResult
    private func apply(_ target: CGRect, to window: AXUIElement) -> CGRect? {
        var landed: CGRect?
        for attempt in 0..<3 {
            if attempt > 0 { usleep(60_000) }
            setSize(target.size, of: window)
            setPosition(target.origin, of: window)
            setSize(target.size, of: window)
            landed = frame(of: window)
            if let landed, isSame(landed, target) { break }
        }
        return landed
    }

    private func setPosition(_ point: CGPoint, of window: AXUIElement) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
    }

    private func setSize(_ size: CGSize, of window: AXUIElement) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
    }

    private func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    private func axValue(_ element: AXUIElement, _ attribute: String) -> AXValue? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID()
        else { return nil }
        return (value as! AXValue)
    }

    private func isSame(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2
            && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
    }
}
