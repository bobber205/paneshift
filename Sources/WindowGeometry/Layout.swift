import CoreGraphics

public enum Direction: Equatable, Sendable {
    case left, right

    public var opposite: Direction {
        self == .left ? .right : .left
    }
}

public struct Snap: Equatable, Sendable {
    public let side: Direction
    public let fractionIndex: Int

    public init(side: Direction, fractionIndex: Int) {
        self.side = side
        self.fractionIndex = fractionIndex
    }
}

public struct Placement: Equatable, Sendable {
    public let frame: CGRect
    public let snap: Snap?

    public init(frame: CGRect, snap: Snap?) {
        self.frame = frame
        self.snap = snap
    }
}

public struct LayoutOptions: Equatable, Sendable {
    public var gap: CGFloat
    public var fractions: [CGFloat]
    public var crossingMode: MultiMonitorCrossingMode
    public var preserveSnapAcrossDisplays: Bool
    public var applyGapToMaximize: Bool

    public static let `default` = LayoutOptions()

    public init(
        gap: CGFloat = 0,
        fractions: [CGFloat] = Layout.fractions,
        crossingMode: MultiMonitorCrossingMode = .moveScreenFirst,
        preserveSnapAcrossDisplays: Bool = true,
        applyGapToMaximize: Bool = true
    ) {
        self.gap = max(0, gap)
        self.fractions = fractions.isEmpty ? Layout.fractions : fractions
        self.crossingMode = crossingMode
        self.preserveSnapAcrossDisplays = preserveSnapAcrossDisplays
        self.applyGapToMaximize = applyGapToMaximize
    }

    public init(settings: PaneShiftSettings) {
        self.init(
            gap: CGFloat(settings.windowGap),
            fractions: settings.widthCycle.fractions,
            crossingMode: settings.crossingMode,
            preserveSnapAcrossDisplays: settings.preserveSnapAcrossDisplays,
            applyGapToMaximize: settings.applyGapToMaximize
        )
    }
}

/// All rects share one coordinate space; which way y points does not matter.
public enum Layout {
    public static let fractions: [CGFloat] = [1.0 / 2, 1.0 / 3, 2.0 / 3]
    static let tolerance: CGFloat = 12

    /// `lastSnap` is what the caller knows the window to be, for windows that
    /// could not take the exact size asked of them (terminals, minimum widths).
    public static func place(
        window: CGRect,
        screens: [CGRect],
        direction: Direction,
        lastSnap: Snap? = nil,
        options: LayoutOptions = .default
    ) -> Placement? {
        let ordered = screens.sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
        guard let index = screenIndex(for: window, in: ordered) else { return nil }
        let screen = ordered[index]
        let fractions = options.fractions
        let known = normalized(lastSnap, count: fractions.count)
            ?? detectSnap(window: window, screen: screen, options: options)

        let neighbour = direction == .left ? index - 1 : index + 1
        let hasNeighbour = ordered.indices.contains(neighbour)

        switch options.crossingMode {
        case .moveScreenFirst:
            if hasNeighbour {
                let target = ordered[neighbour]
                if options.preserveSnapAcrossDisplays, let known {
                    return Placement(frame: snapped(to: target, known, options: options), snap: known)
                }
                return Placement(frame: proportional(window, from: screen, to: target), snap: nil)
            }
            return cycleEdgeSnap(on: screen, direction: direction, known: known, options: options)

        case .snapEdgeFirst:
            // Snap to the requested edge of the current display first. Once already snapped on that
            // edge, cross onto the neighboring display's inner edge (if one exists); otherwise cycle widths.
            if let known, known.side == direction {
                if hasNeighbour {
                    let target = ordered[neighbour]
                    let entrySnap = Snap(side: direction.opposite, fractionIndex: 0)
                    return Placement(frame: snapped(to: target, entrySnap, options: options), snap: entrySnap)
                }
                return cycleEdgeSnap(on: screen, direction: direction, known: known, options: options)
            }
            let edgeSnap = Snap(side: direction, fractionIndex: 0)
            return Placement(frame: snapped(to: screen, edgeSnap, options: options), snap: edgeSnap)
        }
    }

    /// Fills the screen in that direction, or the current one when there is none
    /// or no direction is given.
    public static func maximize(
        window: CGRect,
        screens: [CGRect],
        direction: Direction? = nil,
        options: LayoutOptions = .default
    ) -> Placement? {
        let ordered = screens.sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
        guard let index = screenIndex(for: window, in: ordered) else { return nil }
        var target = ordered[index]
        if let direction {
            let neighbour = direction == .left ? index - 1 : index + 1
            if ordered.indices.contains(neighbour) { target = ordered[neighbour] }
        }
        let frame = maximizedFrame(for: target, options: options)
        return Placement(frame: frame, snap: nil)
    }

    public static func maximizedFrame(for screen: CGRect, options: LayoutOptions = .default) -> CGRect {
        let gap = options.applyGapToMaximize ? options.gap : 0
        guard gap > 0 else { return screen }
        return CGRect(
            x: (screen.minX + gap).rounded(),
            y: (screen.minY + gap).rounded(),
            width: max(1, (screen.width - 2 * gap).rounded()),
            height: max(1, (screen.height - 2 * gap).rounded())
        )
    }

    public static func snapped(
        to screen: CGRect,
        _ snap: Snap,
        options: LayoutOptions = .default
    ) -> CGRect {
        let fractions = options.fractions
        let idx = max(0, min(snap.fractionIndex, fractions.count - 1))
        let gap = options.gap
        // Reserve outer left+right margins (2 * gap) plus 1 inner gutter (gap) so complementary
        // pairs (1/2+1/2, 1/3+2/3, 1/4+3/4) always share an exact symmetric `gap` gutter.
        let availableWidth = max(1, screen.width - 3 * gap)
        let width = max(1, (availableWidth * fractions[idx]).rounded())
        let height = max(1, (screen.height - 2 * gap).rounded())
        let x = snap.side == .left
            ? (screen.minX + gap).rounded()
            : (screen.maxX - gap - width).rounded()
        let y = (screen.minY + gap).rounded()
        return CGRect(x: x, y: y, width: width, height: height)
    }

    public static func detectSnap(
        window: CGRect,
        screen: CGRect,
        options: LayoutOptions = .default
    ) -> Snap? {
        let gap = options.gap
        let expectedY = (screen.minY + gap).rounded()
        let expectedHeight = max(1, (screen.height - 2 * gap).rounded())
        let fullHeight = abs(window.minY - expectedY) <= tolerance
            && abs(window.height - expectedHeight) <= tolerance
        guard fullHeight else { return nil }
        for side in [Direction.left, .right] {
            for index in options.fractions.indices {
                let candidate = snapped(to: screen, Snap(side: side, fractionIndex: index), options: options)
                let matches = abs(window.minX - candidate.minX) <= tolerance
                    && abs(window.width - candidate.width) <= tolerance
                if matches { return Snap(side: side, fractionIndex: index) }
            }
        }
        return nil
    }

    private static func cycleEdgeSnap(
        on screen: CGRect,
        direction: Direction,
        known: Snap?,
        options: LayoutOptions
    ) -> Placement {
        let next: Snap
        if let known, known.side == direction {
            next = Snap(side: direction, fractionIndex: (known.fractionIndex + 1) % options.fractions.count)
        } else {
            next = Snap(side: direction, fractionIndex: 0)
        }
        return Placement(frame: snapped(to: screen, next, options: options), snap: next)
    }

    private static func normalized(_ snap: Snap?, count: Int) -> Snap? {
        guard let snap, count > 0 else { return nil }
        guard snap.fractionIndex >= 0 && snap.fractionIndex < count else { return nil }
        return snap
    }

    static func screenIndex(for window: CGRect, in screens: [CGRect]) -> Int? {
        guard !screens.isEmpty else { return nil }
        let centre = CGPoint(x: window.midX, y: window.midY)
        if let index = screens.firstIndex(where: { $0.contains(centre) }) { return index }

        func overlap(_ screen: CGRect) -> CGFloat {
            let shared = screen.intersection(window)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        func distance(_ screen: CGRect) -> CGFloat {
            let dx = max(screen.minX - centre.x, 0, centre.x - screen.maxX)
            let dy = max(screen.minY - centre.y, 0, centre.y - screen.maxY)
            return dx * dx + dy * dy
        }
        if let best = screens.indices.max(by: { overlap(screens[$0]) < overlap(screens[$1]) }),
           overlap(screens[best]) > 0 {
            return best
        }
        return screens.indices.min(by: { distance(screens[$0]) < distance(screens[$1]) })
    }

    static func proportional(_ window: CGRect, from source: CGRect, to target: CGRect) -> CGRect {
        let width = min(window.width / source.width, 1) * target.width
        let height = min(window.height / source.height, 1) * target.height
        let x = target.minX + (window.minX - source.minX) / source.width * target.width
        let y = target.minY + (window.minY - source.minY) / source.height * target.height
        let clampedX = min(max(x, target.minX), target.maxX - width)
        let clampedY = min(max(y, target.minY), target.maxY - height)
        return CGRect(x: clampedX.rounded(), y: clampedY.rounded(), width: width.rounded(), height: height.rounded())
    }
}
