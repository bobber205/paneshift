import CoreGraphics
import Foundation

/// A visible top-level window snapshot in Quartz top-left coordinates.
public struct ObservedWindow: Equatable, Sendable {
    public let windowNumber: Int
    public let pid: Int32
    public let ownerName: String
    public let frame: CGRect

    public init(windowNumber: Int, pid: Int32, ownerName: String, frame: CGRect) {
        self.windowNumber = windowNumber
        self.pid = pid
        self.ownerName = ownerName
        self.frame = frame
    }
}

public enum SplitAxis: String, Equatable, Sendable {
    /// Divides space into left (`first`) and right (`second`) — produces a vertical draggable seam.
    case horizontal
    /// Divides space into top (`first`) and bottom (`second`) — produces a horizontal draggable seam.
    case vertical
}

public enum FuseSide: Equatable, Sendable {
    case left, right, top, bottom
}

/// Drift-free binary split tree describing a linked group of windows.
public indirect enum GroupNode: Equatable, Sendable {
    case pane(Int)
    case split(axis: SplitAxis, ratio: CGFloat, first: GroupNode, second: GroupNode)

    public var paneIDs: [Int] {
        switch self {
        case .pane(let id):
            return [id]
        case .split(_, _, let first, let second):
            return first.paneIDs + second.paneIDs
        }
    }

    public func contains(_ paneID: Int) -> Bool {
        switch self {
        case .pane(let id): return id == paneID
        case .split(_, _, let first, let second): return first.contains(paneID) || second.contains(paneID)
        }
    }

    /// Computes minimum bounding size for this subtree given per-pane minimum sizes.
    public func minSize(gap: CGFloat, minSizes: [Int: CGSize], defaultMin: CGSize = CGSize(width: 220, height: 160)) -> CGSize {
        switch self {
        case .pane(let id):
            return minSizes[id] ?? defaultMin
        case .split(let axis, _, let first, let second):
            let a = first.minSize(gap: gap, minSizes: minSizes, defaultMin: defaultMin)
            let b = second.minSize(gap: gap, minSizes: minSizes, defaultMin: defaultMin)
            switch axis {
            case .horizontal:
                return CGSize(width: a.width + gap + b.width, height: max(a.height, b.height))
            case .vertical:
                return CGSize(width: max(a.width, b.width), height: a.height + gap + b.height)
            }
        }
    }

    /// Replaces `targetPaneID` with a split containing `targetPaneID` and `newPaneID` on `side`.
    public func inserting(
        paneID newPaneID: Int,
        relativeTo targetPaneID: Int,
        side: FuseSide,
        ratio: CGFloat = 0.5
    ) -> GroupNode {
        let clamped = min(max(ratio, 0.18), 0.82)
        switch self {
        case .pane(let id):
            guard id == targetPaneID else { return self }
            switch side {
            case .left:
                return .split(axis: .horizontal, ratio: clamped, first: .pane(newPaneID), second: .pane(id))
            case .right:
                return .split(axis: .horizontal, ratio: clamped, first: .pane(id), second: .pane(newPaneID))
            case .top:
                return .split(axis: .vertical, ratio: clamped, first: .pane(newPaneID), second: .pane(id))
            case .bottom:
                return .split(axis: .vertical, ratio: clamped, first: .pane(id), second: .pane(newPaneID))
            }
        case .split(let axis, let r, let first, let second):
            return .split(
                axis: axis,
                ratio: r,
                first: first.inserting(paneID: newPaneID, relativeTo: targetPaneID, side: side, ratio: ratio),
                second: second.inserting(paneID: newPaneID, relativeTo: targetPaneID, side: side, ratio: ratio)
            )
        }
    }

    /// Removes `paneID` from the tree, collapsing its parent split cleanly. Returns `nil` if the node itself was `paneID`.
    public func removing(paneID: Int) -> GroupNode? {
        switch self {
        case .pane(let id):
            return id == paneID ? nil : self
        case .split(let axis, let ratio, let first, let second):
            let newFirst = first.removing(paneID: paneID)
            let newSecond = second.removing(paneID: paneID)
            switch (newFirst, newSecond) {
            case (nil, nil): return nil
            case (let kept?, nil): return kept
            case (nil, let kept?): return kept
            case (let f?, let s?): return .split(axis: axis, ratio: ratio, first: f, second: s)
            }
        }
    }
}

/// Interactive interior divider between two split subtrees.
public struct GroupSeam: Equatable, Sendable {
    public let id: String
    public let axis: SplitAxis
    public let containerRect: CGRect
    /// Hit-test rectangle for the invisible hover-reactive seam handle window (inset from corners).
    public let handleRect: CGRect
    /// Exact visual center line of the seam (full length across `containerRect`).
    public let visualLineRect: CGRect

    public init(id: String, axis: SplitAxis, containerRect: CGRect, handleRect: CGRect, visualLineRect: CGRect) {
        self.id = id
        self.axis = axis
        self.containerRect = containerRect
        self.handleRect = handleRect
        self.visualLineRect = visualLineRect
    }
}

/// A linked workspace group of 2+ windows governed by a `GroupNode` split tree inside `bounds`.
public struct WindowGroup: Equatable, Sendable, Identifiable {
    public let id: UUID
    public var bounds: CGRect
    public var root: GroupNode

    public init(id: UUID = UUID(), bounds: CGRect, root: GroupNode) {
        self.id = id
        self.bounds = bounds
        self.root = root
    }

    public var paneIDs: [Int] { root.paneIDs }

    public func contains(_ paneID: Int) -> Bool { root.contains(paneID) }

    /// Computes exact pixel-rounded frames for every pane in the group.
    public func frames(gap: CGFloat = 0) -> [Int: CGRect] {
        var out: [Int: CGRect] = [:]
        collectFrames(node: root, in: bounds, gap: max(0, gap), into: &out)
        return out
    }

    /// Computes all draggable interior seams for the group.
    public func seams(
        gap: CGFloat = 0,
        handleThickness: CGFloat = 12,
        cornerInset: CGFloat = 18
    ) -> [GroupSeam] {
        var out: [GroupSeam] = []
        collectSeams(
            node: root,
            path: "root",
            in: bounds,
            gap: max(0, gap),
            handleThickness: max(8, handleThickness),
            cornerInset: max(0, cornerInset),
            into: &out
        )
        return out
    }

    /// Returns a copy of this group with `seamID`'s split ratio updated for `pointerPosition`
    /// while respecting recursive minimum pane sizes on both sides of the seam.
    public func resizing(
        seamID: String,
        pointerPosition: CGPoint,
        gap: CGFloat = 0,
        minSizes: [Int: CGSize] = [:]
    ) -> WindowGroup {
        let g = max(0, gap)
        let updatedRoot = updateSeamRatio(
            node: root,
            path: "root",
            targetPath: seamID,
            in: bounds,
            pointer: pointerPosition,
            gap: g,
            minSizes: minSizes
        )
        return WindowGroup(id: id, bounds: bounds, root: updatedRoot)
    }

    /// Resets `seamID` back to a clean 50/50 split.
    public func resettingSeam(seamID: String) -> WindowGroup {
        let updatedRoot = setSeamRatio(node: root, path: "root", targetPath: seamID, ratio: 0.5)
        return WindowGroup(id: id, bounds: bounds, root: updatedRoot)
    }

    /// Removes `paneID` from the group. Returns `nil` if fewer than 2 panes remain.
    public func removing(paneID: Int) -> WindowGroup? {
        guard let nextRoot = root.removing(paneID: paneID),
              nextRoot.paneIDs.count >= 2
        else { return nil }
        return WindowGroup(id: id, bounds: bounds, root: nextRoot)
    }

    // MARK: - Private Tree Evaluators

    private func collectFrames(node: GroupNode, in rect: CGRect, gap: CGFloat, into out: inout [Int: CGRect]) {
        switch node {
        case .pane(let id):
            out[id] = CGRect(
                x: rect.minX.rounded(),
                y: rect.minY.rounded(),
                width: max(1, rect.width.rounded()),
                height: max(1, rect.height.rounded())
            )
        case .split(let axis, let ratio, let first, let second):
            let (r1, r2) = splitRect(rect, axis: axis, ratio: ratio, gap: gap)
            collectFrames(node: first, in: r1, gap: gap, into: &out)
            collectFrames(node: second, in: r2, gap: gap, into: &out)
        }
    }

    private func collectSeams(
        node: GroupNode,
        path: String,
        in rect: CGRect,
        gap: CGFloat,
        handleThickness: CGFloat,
        cornerInset: CGFloat,
        into out: inout [GroupSeam]
    ) {
        guard case .split(let axis, let ratio, let first, let second) = node else { return }
        let (r1, r2) = splitRect(rect, axis: axis, ratio: ratio, gap: gap)
        let thick = max(handleThickness, gap)

        switch axis {
        case .horizontal:
            let seamCenterX = ((r1.maxX + r2.minX) * 0.5).rounded()
            let usableInset = min(cornerInset, max(0, rect.height * 0.25))
            let handleRect = CGRect(
                x: (seamCenterX - thick * 0.5).rounded(),
                y: (rect.minY + usableInset).rounded(),
                width: thick.rounded(),
                height: max(12, (rect.height - 2 * usableInset).rounded())
            )
            let visualLine = CGRect(
                x: r1.maxX.rounded(),
                y: rect.minY.rounded(),
                width: max(2, (r2.minX - r1.maxX).rounded()),
                height: rect.height.rounded()
            )
            out.append(GroupSeam(id: path, axis: axis, containerRect: rect, handleRect: handleRect, visualLineRect: visualLine))

        case .vertical:
            let seamCenterY = ((r1.maxY + r2.minY) * 0.5).rounded()
            let usableInset = min(cornerInset, max(0, rect.width * 0.25))
            let handleRect = CGRect(
                x: (rect.minX + usableInset).rounded(),
                y: (seamCenterY - thick * 0.5).rounded(),
                width: max(12, (rect.width - 2 * usableInset).rounded()),
                height: thick.rounded()
            )
            let visualLine = CGRect(
                x: rect.minX.rounded(),
                y: r1.maxY.rounded(),
                width: rect.width.rounded(),
                height: max(2, (r2.minY - r1.maxY).rounded())
            )
            out.append(GroupSeam(id: path, axis: axis, containerRect: rect, handleRect: handleRect, visualLineRect: visualLine))
        }

        collectSeams(node: first, path: "\(path).0", in: r1, gap: gap, handleThickness: handleThickness, cornerInset: cornerInset, into: &out)
        collectSeams(node: second, path: "\(path).1", in: r2, gap: gap, handleThickness: handleThickness, cornerInset: cornerInset, into: &out)
    }

    private func updateSeamRatio(
        node: GroupNode,
        path: String,
        targetPath: String,
        in rect: CGRect,
        pointer: CGPoint,
        gap: CGFloat,
        minSizes: [Int: CGSize]
    ) -> GroupNode {
        guard case .split(let axis, let ratio, let first, let second) = node else { return node }
        if path == targetPath {
            let minA = first.minSize(gap: gap, minSizes: minSizes)
            let minB = second.minSize(gap: gap, minSizes: minSizes)
            let newRatio: CGFloat
            switch axis {
            case .horizontal:
                let available = max(1, rect.width - gap)
                let raw = (pointer.x - rect.minX - gap * 0.5) / available
                let minR = min(0.49, minA.width / available)
                let maxR = max(0.51, 1.0 - (minB.width / available))
                newRatio = min(max(raw, minR), maxR)
            case .vertical:
                let available = max(1, rect.height - gap)
                let raw = (pointer.y - rect.minY - gap * 0.5) / available
                let minR = min(0.49, minA.height / available)
                let maxR = max(0.51, 1.0 - (minB.height / available))
                newRatio = min(max(raw, minR), maxR)
            }
            return .split(axis: axis, ratio: newRatio, first: first, second: second)
        }

        let (r1, r2) = splitRect(rect, axis: axis, ratio: ratio, gap: gap)
        return .split(
            axis: axis,
            ratio: ratio,
            first: updateSeamRatio(node: first, path: "\(path).0", targetPath: targetPath, in: r1, pointer: pointer, gap: gap, minSizes: minSizes),
            second: updateSeamRatio(node: second, path: "\(path).1", targetPath: targetPath, in: r2, pointer: pointer, gap: gap, minSizes: minSizes)
        )
    }

    private func setSeamRatio(node: GroupNode, path: String, targetPath: String, ratio targetRatio: CGFloat) -> GroupNode {
        guard case .split(let axis, let ratio, let first, let second) = node else { return node }
        if path == targetPath {
            return .split(axis: axis, ratio: min(max(targetRatio, 0.15), 0.85), first: first, second: second)
        }
        return .split(
            axis: axis,
            ratio: ratio,
            first: setSeamRatio(node: first, path: "\(path).0", targetPath: targetPath, ratio: targetRatio),
            second: setSeamRatio(node: second, path: "\(path).1", targetPath: targetPath, ratio: targetRatio)
        )
    }

    private func splitRect(_ rect: CGRect, axis: SplitAxis, ratio: CGFloat, gap: CGFloat) -> (CGRect, CGRect) {
        let clamped = min(max(ratio, 0.1), 0.9)
        switch axis {
        case .horizontal:
            let available = max(2, rect.width - gap)
            let w1 = max(1, (available * clamped).rounded())
            let w2 = max(1, (available - w1).rounded())
            let r1 = CGRect(x: rect.minX, y: rect.minY, width: w1, height: rect.height)
            let r2 = CGRect(x: rect.minX + w1 + gap, y: rect.minY, width: w2, height: rect.height)
            return (r1, r2)
        case .vertical:
            let available = max(2, rect.height - gap)
            let h1 = max(1, (available * clamped).rounded())
            let h2 = max(1, (available - h1).rounded())
            let r1 = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: h1)
            let r2 = CGRect(x: rect.minX, y: rect.minY + h1 + gap, width: rect.width, height: h2)
            return (r1, r2)
        }
    }
}

// MARK: - Occlusion-Culled Magnetic Fusion & Keyboard Group Builder

/// Candidate magnetic fusion computed during an explicit `⇧`-drag.
public struct FuseCandidate: Equatable, Sendable {
    public let draggedWindowNumber: Int
    public let anchorWindowNumber: Int
    public let side: FuseSide
    /// Resulting `WindowGroup` if the user drops right now.
    public let resultingGroup: WindowGroup
    /// Exact proposed frame for the dragged window.
    public let proposedDraggedFrame: CGRect
    /// All pane frames in the resulting group (used for landing ghost / coupled split preview).
    public let resultingFrames: [Int: CGRect]
    /// Normalized proximity in `0...1` driving the smooth-min metaball bridge strength.
    public let proximity: CGFloat
    /// Existing group ID replaced if fusing into an already-formed group, or `nil` for a brand-new group.
    public let replacedGroupID: UUID?

    public init(
        draggedWindowNumber: Int,
        anchorWindowNumber: Int,
        side: FuseSide,
        resultingGroup: WindowGroup,
        proposedDraggedFrame: CGRect,
        resultingFrames: [Int: CGRect],
        proximity: CGFloat,
        replacedGroupID: UUID?
    ) {
        self.draggedWindowNumber = draggedWindowNumber
        self.anchorWindowNumber = anchorWindowNumber
        self.side = side
        self.resultingGroup = resultingGroup
        self.proposedDraggedFrame = proposedDraggedFrame
        self.resultingFrames = resultingFrames
        self.proximity = proximity
        self.replacedGroupID = replacedGroupID
    }
}

public enum GroupFusionEngine {
    /// Computes the exposed (unoccluded) fraction `0...1` of a window's 4 edges against `frontOccluders`.
    public struct EdgeVisibility: Equatable, Sendable {
        public let leftFraction: CGFloat
        public let rightFraction: CGFloat
        public let topFraction: CGFloat
        public let bottomFraction: CGFloat

        public func fraction(for side: FuseSide) -> CGFloat {
            switch side {
            case .left: return leftFraction
            case .right: return rightFraction
            case .top: return topFraction
            case .bottom: return bottomFraction
            }
        }
    }

    public static func edgeVisibility(of rect: CGRect, occludedBy occluders: [CGRect]) -> EdgeVisibility {
        // Vertical edges (left at minX, right at maxX): 1D intervals along Y
        let leftOccluders = occluders.compactMap { occ -> ClosedRange<CGFloat>? in
            guard occ.minX <= rect.minX + 6 && occ.maxX >= rect.minX - 6 else { return nil }
            let lo = max(rect.minY, occ.minY)
            let hi = min(rect.maxY, occ.maxY)
            return hi > lo ? lo...hi : nil
        }
        let rightOccluders = occluders.compactMap { occ -> ClosedRange<CGFloat>? in
            guard occ.minX <= rect.maxX + 6 && occ.maxX >= rect.maxX - 6 else { return nil }
            let lo = max(rect.minY, occ.minY)
            let hi = min(rect.maxY, occ.maxY)
            return hi > lo ? lo...hi : nil
        }
        // Horizontal edges (top at minY, bottom at maxY): 1D intervals along X
        let topOccluders = occluders.compactMap { occ -> ClosedRange<CGFloat>? in
            guard occ.minY <= rect.minY + 6 && occ.maxY >= rect.minY - 6 else { return nil }
            let lo = max(rect.minX, occ.minX)
            let hi = min(rect.maxX, occ.maxX)
            return hi > lo ? lo...hi : nil
        }
        let bottomOccluders = occluders.compactMap { occ -> ClosedRange<CGFloat>? in
            guard occ.minY <= rect.maxY + 6 && occ.maxY >= rect.maxY - 6 else { return nil }
            let lo = max(rect.minX, occ.minX)
            let hi = min(rect.maxX, occ.maxX)
            return hi > lo ? lo...hi : nil
        }

        return EdgeVisibility(
            leftFraction: exposedFraction(span: rect.height, blocked: leftOccluders),
            rightFraction: exposedFraction(span: rect.height, blocked: rightOccluders),
            topFraction: exposedFraction(span: rect.width, blocked: topOccluders),
            bottomFraction: exposedFraction(span: rect.width, blocked: bottomOccluders)
        )
    }

    /// Evaluates magnetic fusion targets for `dragged` during an intentional `⇧`-drag.
    /// Completely ignores buried/occluded background windows and respects existing split-tree groups!
    public static func findFuseCandidate(
        dragged: ObservedWindow,
        pointer: CGPoint,
        zOrderedWindows: [ObservedWindow],
        existingGroups: [WindowGroup],
        screenVisible: CGRect,
        gap: CGFloat = 0,
        edgeThreshold: CGFloat = 46
    ) -> FuseCandidate? {
        let g = max(0, gap)
        var occludersAbove: [CGRect] = []
        var best: (candidate: FuseCandidate, score: CGFloat)?

        for win in zOrderedWindows {
            if win.windowNumber == dragged.windowNumber { continue }
            defer { occludersAbove.append(win.frame) }

            guard win.frame.width >= 140, win.frame.height >= 120,
                  overlapFraction(win.frame, screenVisible) >= 0.4
            else { continue }

            let vis = edgeVisibility(of: win.frame, occludedBy: occludersAbove)
            let existingGroup = existingGroups.first { $0.contains(win.windowNumber) }

            // 1) Interior split-zone check: if pointer is inside an unoccluded window's outer edge band
            //    (e.g. dragging Photos onto the lower half of Notes when [Chrome | Notes] fills screen),
            //    propose splitting that window cleanly!
            let totalExposed = max(vis.leftFraction, vis.rightFraction, vis.topFraction, vis.bottomFraction)
            if totalExposed >= 0.25 && win.frame.contains(pointer) {
                let relX = (pointer.x - win.frame.minX) / max(1, win.frame.width)
                let relY = (pointer.y - win.frame.minY) / max(1, win.frame.height)
                let side: FuseSide
                let edgeDistRatio: CGFloat
                let dLeft = relX
                let dRight = 1 - relX
                let dTop = relY
                let dBottom = 1 - relY
                let minRel = min(dLeft, dRight, dTop, dBottom)
                if minRel == dLeft { side = .left; edgeDistRatio = dLeft }
                else if minRel == dRight { side = .right; edgeDistRatio = dRight }
                else if minRel == dTop { side = .top; edgeDistRatio = dTop }
                else { side = .bottom; edgeDistRatio = dBottom }

                // Only trigger interior split when pointer is in the outer 38% band of the target pane
                if edgeDistRatio <= 0.38 {
                    let group: WindowGroup
                    if let existingGroup {
                        let nextRoot = existingGroup.root.inserting(
                            paneID: dragged.windowNumber,
                            relativeTo: win.windowNumber,
                            side: side,
                            ratio: 0.5
                        )
                        group = WindowGroup(id: existingGroup.id, bounds: existingGroup.bounds, root: nextRoot)
                    } else {
                        // Split the ungrouped anchor's own bounds (or screen visible if anchor is near-maximized)
                        let nearMax = win.frame.width >= screenVisible.width * 0.88 && win.frame.height >= screenVisible.height * 0.88
                        let targetBounds = nearMax ? screenVisible.insetBy(dx: g, dy: g) : win.frame
                        let root = GroupNode.pane(win.windowNumber).inserting(
                            paneID: dragged.windowNumber,
                            relativeTo: win.windowNumber,
                            side: side,
                            ratio: 0.5
                        )
                        group = WindowGroup(bounds: targetBounds, root: root)
                    }
                    let frames = group.frames(gap: g)
                    if let draggedTarget = frames[dragged.windowNumber],
                       draggedTarget.width >= 200, draggedTarget.height >= 150
                    {
                        let prox = max(0.35, min(1.0, 1.0 - edgeDistRatio / 0.38))
                        let candidate = FuseCandidate(
                            draggedWindowNumber: dragged.windowNumber,
                            anchorWindowNumber: win.windowNumber,
                            side: side,
                            resultingGroup: group,
                            proposedDraggedFrame: draggedTarget,
                            resultingFrames: frames,
                            proximity: prox,
                            replacedGroupID: existingGroup?.id
                        )
                        let score = edgeDistRatio * 100
                        if best == nil || score < best!.score {
                            best = (candidate, score)
                        }
                    }
                }
                // Stop scanning windows hidden beneath the topmost window under the pointer!
                break
            }

            // 2) Exterior edge-kiss proximity check (like floating Chrome + Notes + Studio in the video!)
            let d = dragged.frame
            let o = win.frame

            // Skip near-maximized ungrouped windows for exterior edge-kiss (no space outside them on screen)
            let isNearMax = o.width >= screenVisible.width * 0.90 && o.height >= screenVisible.height * 0.90
            if isNearMax && existingGroup == nil { continue }

            let yOverlap = min(d.maxY, o.maxY) - max(d.minY, o.minY)
            let xOverlap = min(d.maxX, o.maxX) - max(d.minX, o.minX)

            var edgeChecks: [(side: FuseSide, dist: CGFloat)] = []
            if yOverlap >= min(d.height, o.height) * 0.25 {
                if vis.rightFraction >= 0.25 {
                    edgeChecks.append((.right, abs(d.minX - (o.maxX + g))))
                }
                if vis.leftFraction >= 0.25 {
                    edgeChecks.append((.left, abs(d.maxX - (o.minX - g))))
                }
            }
            if xOverlap >= min(d.width, o.width) * 0.25 {
                if vis.bottomFraction >= 0.25 {
                    edgeChecks.append((.bottom, abs(d.minY - (o.maxY + g))))
                }
                if vis.topFraction >= 0.25 {
                    edgeChecks.append((.top, abs(d.maxY - (o.minY - g))))
                }
            }

            for check in edgeChecks where check.dist <= edgeThreshold {
                guard let group = buildAttachedGroup(
                    dragged: dragged,
                    anchor: win,
                    side: check.side,
                    existingGroup: existingGroup,
                    screenVisible: screenVisible,
                    gap: g
                ) else { continue }

                let frames = group.frames(gap: g)
                guard let draggedTarget = frames[dragged.windowNumber],
                      draggedTarget.width >= 200, draggedTarget.height >= 150
                else { continue }

                let prox = max(0, min(1, 1 - check.dist / edgeThreshold))
                let candidate = FuseCandidate(
                    draggedWindowNumber: dragged.windowNumber,
                    anchorWindowNumber: win.windowNumber,
                    side: check.side,
                    resultingGroup: group,
                    proposedDraggedFrame: draggedTarget,
                    resultingFrames: frames,
                    proximity: prox,
                    replacedGroupID: existingGroup?.id
                )
                let score = check.dist
                if best == nil || score < best!.score {
                    best = (candidate, score)
                }
            }
        }

        return best?.candidate
    }

    /// Builds a `WindowGroup` from already-adjacent unoccluded snapped windows on `screenVisible`
    /// (powers `⌃⌥⌘G` "Link / Unlink Adjacent Group").
    public static func buildGroupFromAdjacent(
        seedWindowNumber: Int,
        zOrderedWindows: [ObservedWindow],
        screenVisible: CGRect,
        gap: CGFloat = 0,
        tolerance: CGFloat = 20
    ) -> WindowGroup? {
        guard let seed = zOrderedWindows.first(where: { $0.windowNumber == seedWindowNumber }) else {
            return nil
        }

        // Collect unoccluded windows on the same display
        var unoccluded: [ObservedWindow] = []
        var above: [CGRect] = []
        for win in zOrderedWindows {
            if overlapFraction(win.frame, screenVisible) >= 0.4 {
                let vis = edgeVisibility(of: win.frame, occludedBy: above)
                if max(vis.leftFraction, vis.rightFraction, vis.topFraction, vis.bottomFraction) >= 0.25 {
                    unoccluded.append(win)
                }
            }
            above.append(win.frame)
        }

        let maxTouch = max(0, gap) + tolerance
        var cluster: [ObservedWindow] = [seed]
        var pool = unoccluded.filter { $0.windowNumber != seed.windowNumber }
        var grew = true
        while grew && cluster.count < 4 {
            grew = false
            var remaining: [ObservedWindow] = []
            for candidate in pool {
                if cluster.contains(where: { areFlushAdjacent($0.frame, candidate.frame, maxGap: maxTouch) }) {
                    cluster.append(candidate)
                    grew = true
                } else {
                    remaining.append(candidate)
                }
            }
            pool = remaining
        }

        guard cluster.count >= 2 else { return nil }
        let unionBounds = cluster.reduce(cluster[0].frame) { $0.union($1.frame) }
        guard let root = inferSplitTree(from: cluster, bounds: unionBounds, gap: max(0, gap), tolerance: tolerance) else {
            return nil
        }
        return WindowGroup(bounds: unionBounds, root: root)
    }

    // MARK: - Private Helpers

    private static func buildAttachedGroup(
        dragged: ObservedWindow,
        anchor: ObservedWindow,
        side: FuseSide,
        existingGroup: WindowGroup?,
        screenVisible: CGRect,
        gap: CGFloat
    ) -> WindowGroup? {
        let safeBounds = screenVisible.insetBy(dx: gap, dy: gap)

        if let existingGroup {
            // Attach inside the existing group by splitting the anchor pane (or expanding group bounds if there's open room)
            let nextRoot = existingGroup.root.inserting(
                paneID: dragged.windowNumber,
                relativeTo: anchor.windowNumber,
                side: side,
                ratio: 0.5
            )
            return WindowGroup(id: existingGroup.id, bounds: existingGroup.bounds, root: nextRoot)
        }

        // Brand-new 2-window group: preserve natural combined size on open desktop, clamped to display!
        let a = anchor.frame
        let d = dragged.frame
        let combined: CGRect
        let ratio: CGFloat
        let root: GroupNode

        switch side {
        case .right:
            let totalW = min(a.width + gap + d.width, safeBounds.maxX - a.minX)
            let w = min(max(440 + gap, totalW), safeBounds.width)
            let x = min(max(a.minX, safeBounds.minX), safeBounds.maxX - w)
            let h = min(a.height, safeBounds.height)
            let y = min(max(a.minY, safeBounds.minY), safeBounds.maxY - h)
            combined = CGRect(x: x.rounded(), y: y.rounded(), width: w.rounded(), height: h.rounded())
            ratio = min(max(a.width / max(1, w - gap), 0.25), 0.75)
            root = .split(axis: .horizontal, ratio: ratio, first: .pane(anchor.windowNumber), second: .pane(dragged.windowNumber))

        case .left:
            let totalW = min(a.width + gap + d.width, a.maxX - safeBounds.minX)
            let w = min(max(440 + gap, totalW), safeBounds.width)
            let x = max(safeBounds.minX, a.maxX - w)
            let h = min(a.height, safeBounds.height)
            let y = min(max(a.minY, safeBounds.minY), safeBounds.maxY - h)
            combined = CGRect(x: x.rounded(), y: y.rounded(), width: w.rounded(), height: h.rounded())
            ratio = min(max(d.width / max(1, w - gap), 0.25), 0.75)
            root = .split(axis: .horizontal, ratio: ratio, first: .pane(dragged.windowNumber), second: .pane(anchor.windowNumber))

        case .bottom:
            let totalH = min(a.height + gap + d.height, safeBounds.maxY - a.minY)
            let h = min(max(320 + gap, totalH), safeBounds.height)
            let y = min(max(a.minY, safeBounds.minY), safeBounds.maxY - h)
            let w = min(a.width, safeBounds.width)
            let x = min(max(a.minX, safeBounds.minX), safeBounds.maxX - w)
            combined = CGRect(x: x.rounded(), y: y.rounded(), width: w.rounded(), height: h.rounded())
            ratio = min(max(a.height / max(1, h - gap), 0.25), 0.75)
            root = .split(axis: .vertical, ratio: ratio, first: .pane(anchor.windowNumber), second: .pane(dragged.windowNumber))

        case .top:
            let totalH = min(a.height + gap + d.height, a.maxY - safeBounds.minY)
            let h = min(max(320 + gap, totalH), safeBounds.height)
            let y = max(safeBounds.minY, a.maxY - h)
            let w = min(a.width, safeBounds.width)
            let x = min(max(a.minX, safeBounds.minX), safeBounds.maxX - w)
            combined = CGRect(x: x.rounded(), y: y.rounded(), width: w.rounded(), height: h.rounded())
            ratio = min(max(d.height / max(1, h - gap), 0.25), 0.75)
            root = .split(axis: .vertical, ratio: ratio, first: .pane(dragged.windowNumber), second: .pane(anchor.windowNumber))
        }

        return WindowGroup(bounds: combined, root: root)
    }

    /// Recursively partitions a cluster of flush windows into a binary `GroupNode` split tree.
    private static func inferSplitTree(
        from windows: [ObservedWindow],
        bounds: CGRect,
        gap: CGFloat,
        tolerance: CGFloat
    ) -> GroupNode? {
        if windows.count == 1 {
            return .pane(windows[0].windowNumber)
        }

        // Try vertical guillotine cuts (horizontal split: left | right)
        let sortedX = windows.sorted { $0.frame.minX < $1.frame.minX }
        for idx in 0..<(sortedX.count - 1) {
            let cutX = sortedX[idx].frame.maxX
            let leftSet = windows.filter { $0.frame.maxX <= cutX + tolerance }
            let rightSet = windows.filter { $0.frame.minX >= cutX - tolerance }
            if !leftSet.isEmpty && !rightSet.isEmpty && leftSet.count + rightSet.count == windows.count {
                let leftBounds = leftSet.reduce(leftSet[0].frame) { $0.union($1.frame) }
                let rightBounds = rightSet.reduce(rightSet[0].frame) { $0.union($1.frame) }
                if let n1 = inferSplitTree(from: leftSet, bounds: leftBounds, gap: gap, tolerance: tolerance),
                   let n2 = inferSplitTree(from: rightSet, bounds: rightBounds, gap: gap, tolerance: tolerance)
                {
                    let ratio = min(max(leftBounds.width / max(1, bounds.width - gap), 0.15), 0.85)
                    return .split(axis: .horizontal, ratio: ratio, first: n1, second: n2)
                }
            }
        }

        // Try horizontal guillotine cuts (vertical split: top / bottom)
        let sortedY = windows.sorted { $0.frame.minY < $1.frame.minY }
        for idx in 0..<(sortedY.count - 1) {
            let cutY = sortedY[idx].frame.maxY
            let topSet = windows.filter { $0.frame.maxY <= cutY + tolerance }
            let bottomSet = windows.filter { $0.frame.minY >= cutY - tolerance }
            if !topSet.isEmpty && !bottomSet.isEmpty && topSet.count + bottomSet.count == windows.count {
                let topBounds = topSet.reduce(topSet[0].frame) { $0.union($1.frame) }
                let bottomBounds = bottomSet.reduce(bottomSet[0].frame) { $0.union($1.frame) }
                if let n1 = inferSplitTree(from: topSet, bounds: topBounds, gap: gap, tolerance: tolerance),
                   let n2 = inferSplitTree(from: bottomSet, bounds: bottomBounds, gap: gap, tolerance: tolerance)
                {
                    let ratio = min(max(topBounds.height / max(1, bounds.height - gap), 0.15), 0.85)
                    return .split(axis: .vertical, ratio: ratio, first: n1, second: n2)
                }
            }
        }

        return nil
    }

    private static func exposedFraction(span: CGFloat, blocked: [ClosedRange<CGFloat>]) -> CGFloat {
        guard span > 1 else { return 0 }
        guard !blocked.isEmpty else { return 1 }
        let sorted = blocked.sorted { $0.lowerBound < $1.lowerBound }
        var merged: [ClosedRange<CGFloat>] = []
        for interval in sorted {
            if let last = merged.last, interval.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, interval.upperBound)
            } else {
                merged.append(interval)
            }
        }
        let covered = merged.reduce(CGFloat(0)) { $0 + ($1.upperBound - $1.lowerBound) }
        return max(0, min(1, 1 - covered / span))
    }

    private static func areFlushAdjacent(_ a: CGRect, _ b: CGRect, maxGap: CGFloat) -> Bool {
        let yOverlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        if yOverlap >= 40 {
            if abs(b.minX - a.maxX) <= maxGap || abs(a.minX - b.maxX) <= maxGap {
                return true
            }
        }
        let xOverlap = min(a.maxX, b.maxX) - max(a.minX, b.minX)
        if xOverlap >= 40 {
            if abs(b.minY - a.maxY) <= maxGap || abs(a.minY - b.maxY) <= maxGap {
                return true
            }
        }
        return false
    }

    private static func overlapFraction(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let inter = a.intersection(b)
        guard !inter.isNull else { return 0 }
        return (inter.width * inter.height) / max(1, a.width * a.height)
    }
}
