import CoreGraphics
import Testing
@testable import WindowGeometry

@Test func bentoSplitTreeComputesTJunctionFramesAndCoupledSeamResize() {
    let bounds = CGRect(x: 100, y: 80, width: 1008, height: 680)
    let tree: GroupNode = .split(
        axis: .horizontal,
        ratio: 0.5,
        first: .pane(1), // Chrome (left)
        second: .split(
            axis: .vertical,
            ratio: 0.5,
            first: .pane(2),  // Notes (top-right)
            second: .pane(3)  // Photos (bottom-right)
        )
    )
    let group = WindowGroup(bounds: bounds, root: tree)
    let frames = group.frames(gap: 8)

    #expect(frames[1] == CGRect(x: 100, y: 80, width: 500, height: 680))
    #expect(frames[2] == CGRect(x: 608, y: 80, width: 500, height: 336))
    #expect(frames[3] == CGRect(x: 608, y: 424, width: 500, height: 336))

    // Drag the main vertical seam ("root") rightward by +100px: Chrome widens while BOTH Notes & Photos narrow!
    let seams = group.seams(gap: 8)
    #expect(seams.count == 2)
    #expect(seams[0].id == "root")
    #expect(seams[0].axis == .horizontal)

    let resized = group.resizing(seamID: "root", pointerPosition: CGPoint(x: 704, y: 300), gap: 8)
    let nextFrames = resized.frames(gap: 8)
    #expect(nextFrames[1]!.width == 600)
    #expect(nextFrames[2]!.minX == 708)
    #expect(nextFrames[2]!.width == 400)
    #expect(nextFrames[3]!.minX == 708)
    #expect(nextFrames[3]!.width == 400)
}

@Test func seamResizeRespectsRecursiveMinimumSizes() {
    let bounds = CGRect(x: 0, y: 0, width: 1000, height: 700)
    let tree: GroupNode = .split(
        axis: .horizontal,
        ratio: 0.5,
        first: .pane(1),
        second: .split(axis: .vertical, ratio: 0.5, first: .pane(2), second: .pane(3))
    )
    let group = WindowGroup(bounds: bounds, root: tree)
    let minSizes: [Int: CGSize] = [
        1: CGSize(width: 300, height: 200),
        2: CGSize(width: 350, height: 200),
        3: CGSize(width: 400, height: 200), // Tightest min width on right side!
    ]

    // Try dragging seam all the way to x = 950 — must stop so pane 3 keeps >= 400px width
    let clamped = group.resizing(seamID: "root", pointerPosition: CGPoint(x: 950, y: 300), gap: 0, minSizes: minSizes)
    let frames = clamped.frames(gap: 0)
    #expect(frames[3]!.width >= 400)
    #expect(frames[2]!.width >= 400)
    #expect(frames[1]!.width <= 600)
}

@Test func occlusionCullingHidesBuriedBackgroundWindowsFromFusion() {
    let screen = CGRect(x: 0, y: 30, width: 1920, height: 975)
    let frontChrome = ObservedWindow(windowNumber: 10, pid: 1, ownerName: "Chrome", frame: CGRect(x: 0, y: 30, width: 1920, height: 975))
    let buriedSlack = ObservedWindow(windowNumber: 11, pid: 2, ownerName: "Slack", frame: CGRect(x: 100, y: 100, width: 600, height: 600))

    let vis = GroupFusionEngine.edgeVisibility(of: buriedSlack.frame, occludedBy: [frontChrome.frame])
    #expect(vis.leftFraction == 0)
    #expect(vis.rightFraction == 0)
    #expect(vis.topFraction == 0)
    #expect(vis.bottomFraction == 0)

    // Dragging a small Notes window near buriedSlack's edge must NOT fuse with buriedSlack!
    let draggedNotes = ObservedWindow(windowNumber: 12, pid: 3, ownerName: "Notes", frame: CGRect(x: 715, y: 120, width: 400, height: 500))
    let candidate = GroupFusionEngine.findFuseCandidate(
        dragged: draggedNotes,
        pointer: CGPoint(x: 800, y: 135),
        zOrderedWindows: [draggedNotes, frontChrome, buriedSlack],
        existingGroups: [],
        screenVisible: screen,
        gap: 8
    )
    #expect(candidate?.anchorWindowNumber != 11)
}

@Test func buildGroupFromAdjacentInfersThreePaneBentoTree() {
    let screen = CGRect(x: 0, y: 30, width: 1920, height: 975)
    let chrome = ObservedWindow(windowNumber: 1, pid: 10, ownerName: "Chrome", frame: CGRect(x: 0, y: 30, width: 956, height: 975))
    let notes = ObservedWindow(windowNumber: 2, pid: 20, ownerName: "Notes", frame: CGRect(x: 964, y: 30, width: 956, height: 484))
    let photos = ObservedWindow(windowNumber: 3, pid: 30, ownerName: "Photos", frame: CGRect(x: 964, y: 522, width: 956, height: 483))

    let group = GroupFusionEngine.buildGroupFromAdjacent(
        seedWindowNumber: 1,
        zOrderedWindows: [chrome, notes, photos],
        screenVisible: screen,
        gap: 8
    )
    #expect(group != nil)
    #expect(Set(group?.paneIDs ?? []) == Set([1, 2, 3]))
    #expect(group?.seams(gap: 8).count == 2)
}

@Test func removingPaneCollapsesTreeAndDissolvesTwoPaneGroup() {
    let bounds = CGRect(x: 0, y: 0, width: 1000, height: 700)
    let threePane = WindowGroup(
        bounds: bounds,
        root: .split(axis: .horizontal, ratio: 0.5, first: .pane(1), second: .split(axis: .vertical, ratio: 0.5, first: .pane(2), second: .pane(3)))
    )
    let afterRemove = threePane.removing(paneID: 3)
    #expect(afterRemove != nil)
    #expect(afterRemove?.paneIDs == [1, 2])

    let dissolved = afterRemove?.removing(paneID: 2)
    #expect(dissolved == nil)
}
