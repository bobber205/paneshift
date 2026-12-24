import AppKit

/// Menu bar template silhouette matching the Cobalt Split Pane app icon:
/// a rounded display frame containing a solid left pane, an outlined right pane,
/// and a crisp horizontal shift arrow (`→`) bridging across the split.
enum StatusIcon {
    static let pointSize = NSSize(width: 18, height: 18)

    static func image() -> NSImage {
        let image = NSImage(size: pointSize, flipped: false) { rect in
            draw(in: rect, color: .black)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "PaneShift"
        return image
    }

    /// Draws in an 18 x 18 design grid scaled to fill `rect` (bottom-left origin).
    static func draw(in rect: NSRect, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / 18, y: rect.height / 18)

        // Draw into a transparency layer so `.clear` knocks out only the left pane
        // without punching through an opaque preview swatch background.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        defer { context.endTransparencyLayer() }

        color.setFill()
        color.setStroke()

        // Outer rounded display frame
        let frameLine: CGFloat = 1.25
        let outerFrame = NSBezierPath(
            roundedRect: NSRect(x: 1.0, y: 2.6, width: 16.0, height: 12.8).insetBy(dx: frameLine / 2, dy: frameLine / 2),
            xRadius: 2.7,
            yRadius: 2.7
        )
        outerFrame.lineWidth = frameLine
        outerFrame.stroke()

        // Left solid pane + right outlined pane
        let paneY: CGFloat = 4.9
        let paneH: CGFloat = 8.2
        let leftPane = NSRect(x: 3.1, y: paneY, width: 5.5, height: paneH)
        let rightPane = NSRect(x: 9.4, y: paneY, width: 5.5, height: paneH)

        NSBezierPath(roundedRect: leftPane, xRadius: 1.25, yRadius: 1.25).fill()

        let rightLine: CGFloat = 1.05
        let rightOutline = NSBezierPath(
            roundedRect: rightPane.insetBy(dx: rightLine / 2, dy: rightLine / 2),
            xRadius: 1.0,
            yRadius: 1.0
        )
        rightOutline.lineWidth = rightLine
        rightOutline.stroke()

        // Center horizontal shift arrow (`→`) bridging from left pane into right pane.
        // Knock out a clean channel through the left pane and right pane's left border first.
        let midY: CGFloat = paneY + paneH / 2
        let shaftStartX: CGFloat = 5.4
        let tipX: CGFloat = 12.6
        let headBackX: CGFloat = 10.6
        let headHalfH: CGFloat = 1.85

        func makeArrowPath() -> NSBezierPath {
            let p = NSBezierPath()
            p.lineCapStyle = .round
            p.lineJoinStyle = .round
            p.move(to: NSPoint(x: shaftStartX, y: midY))
            p.line(to: NSPoint(x: tipX, y: midY))
            p.move(to: NSPoint(x: headBackX, y: midY + headHalfH))
            p.line(to: NSPoint(x: tipX, y: midY))
            p.line(to: NSPoint(x: headBackX, y: midY - headHalfH))
            return p
        }

        // Knockout halo so the arrow reads cleanly over the solid left pane & center seam
        context.saveGState()
        context.setBlendMode(.clear)
        let knockout = makeArrowPath()
        knockout.lineWidth = 2.6
        knockout.stroke()
        context.restoreGState()

        // Crisp foreground arrow
        color.setStroke()
        let arrow = makeArrowPath()
        arrow.lineWidth = 1.25
        arrow.stroke()
    }

    /// Writes a large light-and-dark preview of the icon, for the README.
    static func writePreview(to url: URL) throws {
        let scale: CGFloat = 16
        let tile = NSSize(width: 18 * scale + 96, height: 18 * scale + 96)
        let size = NSSize(width: tile.width * 2, height: tile.height)
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width),
            pixelsHigh: Int(size.height),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw CocoaError(.fileWriteUnknown)
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let swatches: [(NSColor, NSColor)] = [
            (NSColor(white: 0.93, alpha: 1), .black),
            (NSColor(white: 0.13, alpha: 1), .white),
        ]
        for (index, swatch) in swatches.enumerated() {
            let origin = NSPoint(x: CGFloat(index) * tile.width, y: 0)
            swatch.0.setFill()
            NSRect(origin: origin, size: tile).fill()
            draw(
                in: NSRect(x: origin.x + 48, y: 48, width: 18 * scale, height: 18 * scale),
                color: swatch.1
            )
        }
        NSGraphicsContext.restoreGraphicsState()

        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: url)
    }
}
