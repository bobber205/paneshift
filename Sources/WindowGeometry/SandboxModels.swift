import CoreGraphics
import Foundation

public struct ScreenMetrics: Equatable, Sendable {
    /// Full display frame in top-left-origin Quartz/Shortcuts coordinates.
    public let fullFrame: CGRect
    /// Visible display frame (excluding menu bar and Dock) in Quartz/Shortcuts coordinates.
    public let visibleFrame: CGRect

    public init(fullFrame: CGRect, visibleFrame: CGRect) {
        self.fullFrame = fullFrame
        self.visibleFrame = visibleFrame
    }
}

public enum FullScreenDetector {
    /// Detects native macOS fullscreen windows without requiring Accessibility APIs:
    /// a fullscreen window fills the entire display frame (including menu bar area).
    public static func isFullScreen(
        frame: CGRect,
        screens: [ScreenMetrics],
        tolerance: CGFloat = 2
    ) -> Bool {
        for screen in screens {
            let full = screen.fullFrame
            let matchesFull = abs(frame.minX - full.minX) <= tolerance
                && abs(frame.minY - full.minY) <= tolerance
                && abs(frame.width - full.width) <= tolerance
                && abs(frame.height - full.height) <= tolerance
            if matchesFull {
                let visible = screen.visibleFrame
                let visibleDiffers = abs(full.height - visible.height) > tolerance
                    || abs(full.minY - visible.minY) > tolerance
                if visibleDiffers {
                    return true
                }
            }
        }
        return false
    }
}

/// JSON payload passed as input to the bundled 'PaneShift Move' helper shortcut.
/// Includes optional pre-move source bounds (`ox`, `oy`, `ow`, `oh`) so Shortcuts can
/// disambiguate multi-window apps and skip floating `layer = 3` overlays.
public struct ShortcutMovePayload: Codable, Equatable, Sendable {
    public let app: String
    public let x: Int
    public let y: Int
    public let w: Int
    public let h: Int
    public let ox: Int?
    public let oy: Int?
    public let ow: Int?
    public let oh: Int?

    public init(app: String, frame: CGRect, sourceFrame: CGRect? = nil) {
        self.app = app
        self.x = Int(frame.minX.rounded())
        self.y = Int(frame.minY.rounded())
        self.w = max(1, Int(frame.size.width.rounded()))
        self.h = max(1, Int(frame.size.height.rounded()))
        if let src = sourceFrame {
            self.ox = Int(src.minX.rounded())
            self.oy = Int(src.minY.rounded())
            self.ow = max(1, Int(src.size.width.rounded()))
            self.oh = max(1, Int(src.size.height.rounded()))
        } else {
            self.ox = nil
            self.oy = nil
            self.ow = nil
            self.oh = nil
        }
    }

    public func jsonString() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        guard let string = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        return string
    }
}
