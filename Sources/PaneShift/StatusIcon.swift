import AppKit

/// A screen holding two tiled windows: the left one solid, the right one outlined.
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

    /// Draws in an 18 x 18 design grid scaled to fill `rect`.
    static func draw(in rect: NSRect, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / 18, y: rect.height / 18)

        color.setFill()
        color.setStroke()

        let screenLine: CGFloat = 1.3
        let screen = NSBezierPath(
            roundedRect: NSRect(x: 1, y: 3, width: 16, height: 12).insetBy(dx: screenLine / 2, dy: screenLine / 2),
            xRadius: 2.6,
            yRadius: 2.6
        )
        screen.lineWidth = screenLine
        screen.stroke()

        let paneWidth: CGFloat = 5.3
        let paneHeight: CGFloat = 6.8
        let paneY: CGFloat = 5.6
        let leftPane = NSRect(x: 3.4, y: paneY, width: paneWidth, height: paneHeight)
        let rightPane = NSRect(x: 14.6 - paneWidth, y: paneY, width: paneWidth, height: paneHeight)

        NSBezierPath(roundedRect: leftPane, xRadius: 1.1, yRadius: 1.1).fill()

        let paneLine: CGFloat = 1
        let outline = NSBezierPath(
            roundedRect: rightPane.insetBy(dx: paneLine / 2, dy: paneLine / 2),
            xRadius: 0.8,
            yRadius: 0.8
        )
        outline.lineWidth = paneLine
        outline.stroke()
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
