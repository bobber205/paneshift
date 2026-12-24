import AppKit
import CoreGraphics
import WindowGeometry

/// Snapshot of the currently focused application's frontmost standard window,
/// gathered purely via sandbox-safe WindowServer and AppKit APIs (no Accessibility
/// or Screen Recording permissions required).
struct FrontmostWindow: Equatable, Sendable {
    let ownerName: String
    let pid: pid_t
    let windowNumber: Int
    let frame: CGRect
    let isFullScreen: Bool
}

enum WindowInspector {
    /// Converts `NSScreen.screens` to top-left-origin Quartz/Shortcuts coordinates.
    static func screenMetrics() -> [ScreenMetrics] {
        guard let primaryHeight = NSScreen.screens.first?.frame.height else { return [] }
        return NSScreen.screens.map { screen in
            let full = screen.frame
            let visible = screen.visibleFrame
            return ScreenMetrics(
                fullFrame: CGRect(
                    x: full.minX,
                    y: primaryHeight - full.maxY,
                    width: full.width,
                    height: full.height
                ),
                visibleFrame: CGRect(
                    x: visible.minX,
                    y: primaryHeight - visible.maxY,
                    width: visible.width,
                    height: visible.height
                )
            )
        }
    }

    static func visibleScreenFrames() -> [CGRect] {
        screenMetrics().map(\.visibleFrame)
    }

    /// Returns the frontmost standard window of the active application (ignoring PaneShift itself).
    static func frontmostWindow(
        excludingPID: pid_t = ProcessInfo.processInfo.processIdentifier
    ) -> FrontmostWindow? {
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.processIdentifier != excludingPID
        else {
            return nil
        }

        return topWindow(
            forPID: frontApp.processIdentifier,
            fallbackOwnerName: frontApp.localizedName,
            screens: screenMetrics()
        )
    }

    /// Reads the topmost on-screen layer-0 window for `pid` from WindowServer.
    static func topWindow(
        forPID pid: pid_t,
        fallbackOwnerName: String? = nil,
        screens: [ScreenMetrics] = screenMetrics()
    ) -> FrontmostWindow? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        return selectTopWindow(
            from: rawList,
            pid: pid,
            fallbackOwnerName: fallbackOwnerName,
            screens: screens
        )
    }

    /// Pure selection helper for unit testing and reuse.
    static func selectTopWindow(
        from windowList: [[String: Any]],
        pid: pid_t,
        fallbackOwnerName: String?,
        screens: [ScreenMetrics]
    ) -> FrontmostWindow? {
        for info in windowList {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? Int32,
                  ownerPID == pid
            else { continue }

            let layer = (info[kCGWindowLayer as String] as? Int) ?? -1
            guard layer == 0 else { continue }

            let alpha = (info[kCGWindowAlpha as String] as? Double) ?? 1.0
            guard alpha > 0 else { continue }

            var rect = CGRect.zero
            guard let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  CGRectMakeWithDictionaryRepresentation(boundsDict, &rect),
                  rect.width >= 50,
                  rect.height >= 50
            else { continue }

            let ownerName = (info[kCGWindowOwnerName as String] as? String)
                ?? fallbackOwnerName
                ?? ""
            guard !ownerName.isEmpty else { continue }

            let windowNumber = (info[kCGWindowNumber as String] as? Int) ?? 0
            let fullScreen = FullScreenDetector.isFullScreen(frame: rect, screens: screens)
            return FrontmostWindow(
                ownerName: ownerName,
                pid: pid,
                windowNumber: windowNumber,
                frame: rect,
                isFullScreen: fullScreen
            )
        }
        return nil
    }
}
