import CoreGraphics
import Testing
@testable import WindowGeometry

private let left = CGRect(x: 0, y: 25, width: 1920, height: 1055)
private let right = CGRect(x: 1920, y: 25, width: 1728, height: 1050)
private let both = [right, left]

private let leftHalf = Snap(side: .left, fractionIndex: 0)
private let leftThird = Snap(side: .left, fractionIndex: 1)
private let leftTwoThirds = Snap(side: .left, fractionIndex: 2)
private let rightHalf = Snap(side: .right, fractionIndex: 0)

@Test func movesToTheScreenInThatDirection() {
    let window = CGRect(x: 2400, y: 200, width: 864, height: 525)
    let placement = Layout.place(window: window, screens: both, direction: .left)
    #expect(placement?.snap == nil)
    #expect(placement?.frame == CGRect(x: 533, y: 201, width: 960, height: 528))
}

@Test func halvesWhenThereIsNoScreenInThatDirection() {
    let window = CGRect(x: 300, y: 200, width: 900, height: 600)
    let placement = Layout.place(window: window, screens: both, direction: .left)
    #expect(placement?.snap == leftHalf)
    #expect(placement?.frame == CGRect(x: 0, y: 25, width: 960, height: 1055))
}

@Test func halvesAgainstTheRightEdgeOfTheRightScreen() {
    let window = CGRect(x: 2400, y: 200, width: 864, height: 525)
    let placement = Layout.place(window: window, screens: both, direction: .right)
    #expect(placement?.snap == rightHalf)
    #expect(placement?.frame == CGRect(x: 2784, y: 25, width: 864, height: 1050))
}

@Test func repeatedPressesCycleHalfThirdTwoThirds() {
    var window = CGRect(x: 300, y: 200, width: 900, height: 600)
    var seen: [Snap?] = []
    for _ in 0..<4 {
        let placement = Layout.place(window: window, screens: both, direction: .left)!
        seen.append(placement.snap)
        window = placement.frame
    }
    #expect(seen == [leftHalf, leftThird, leftTwoThirds, leftHalf])
    #expect(Layout.snapped(to: left, leftThird).width == 640)
    #expect(Layout.snapped(to: left, leftTwoThirds).width == 1280)
}

@Test func snappedWindowKeepsItsSnapOnTheOtherScreen() {
    let window = Layout.snapped(to: left, leftHalf)
    let placement = Layout.place(window: window, screens: both, direction: .right)
    #expect(placement?.snap == leftHalf)
    #expect(placement?.frame == CGRect(x: 1920, y: 25, width: 864, height: 1050))
}

@Test func oppositeSideSnapStartsAtHalf() {
    let window = Layout.snapped(to: right, Snap(side: .left, fractionIndex: 1))
    let placement = Layout.place(window: window, screens: both, direction: .right)
    #expect(placement?.snap == rightHalf)
}

@Test func hintWinsWhenTheWindowCouldNotTakeTheExactSize() {
    let stubborn = CGRect(x: 0, y: 25, width: 1100, height: 1055)
    #expect(Layout.detectSnap(window: stubborn, screen: left) == nil)
    let placement = Layout.place(window: stubborn, screens: both, direction: .left, lastSnap: leftHalf)
    #expect(placement?.snap == leftThird)
}

@Test func singleScreenCyclesInBothDirections() {
    let window = CGRect(x: 300, y: 200, width: 900, height: 600)
    #expect(Layout.place(window: window, screens: [left], direction: .left)?.snap == leftHalf)
    #expect(Layout.place(window: window, screens: [left], direction: .right)?.snap == rightHalf)
}

@Test func threeScreensStepOneAtATime() {
    let far = CGRect(x: 3648, y: 0, width: 1920, height: 1080)
    let window = CGRect(x: 100, y: 100, width: 960, height: 528)
    let first = Layout.place(window: window, screens: [far, right, left], direction: .right)!
    #expect(right.contains(CGPoint(x: first.frame.midX, y: first.frame.midY)))
    let second = Layout.place(window: first.frame, screens: [far, right, left], direction: .right)!
    #expect(far.contains(CGPoint(x: second.frame.midX, y: second.frame.midY)))
}

@Test func windowOffEveryScreenUsesTheNearestOne() {
    let window = CGRect(x: -3000, y: 100, width: 400, height: 300)
    let placement = Layout.place(window: window, screens: both, direction: .left)
    #expect(placement?.snap == leftHalf)
}

@Test func noScreensMeansNoPlacement() {
    let window = CGRect(x: 0, y: 0, width: 400, height: 300)
    #expect(Layout.place(window: window, screens: [], direction: .left) == nil)
}

@Test func maximizeFillsTheScreenInThatDirection() {
    let window = CGRect(x: 300, y: 200, width: 900, height: 600)
    #expect(Layout.maximize(window: window, screens: both, direction: .right)?.frame == right)
    #expect(Layout.maximize(window: Layout.snapped(to: right, rightHalf), screens: both, direction: .left)?.frame == left)
}

@Test func maximizeFillsTheCurrentScreenWhenThereIsNoneInThatDirection() {
    let window = CGRect(x: 300, y: 200, width: 900, height: 600)
    let placement = Layout.maximize(window: window, screens: both, direction: .left)
    #expect(placement?.frame == left)
    #expect(placement?.snap == nil)
}

@Test func maximizeWithoutADirectionFillsTheCurrentScreen() {
    let window = CGRect(x: 2400, y: 200, width: 864, height: 525)
    #expect(Layout.maximize(window: window, screens: both)?.frame == right)
}

@Test func windowGapCreatesSymmetricalOuterMarginsAndInnerGutter() {
    let opts = LayoutOptions(gap: 8)
    let leftHalfRect = Layout.snapped(to: left, leftHalf, options: opts)
    let rightHalfRect = Layout.snapped(to: left, rightHalf, options: opts)

    #expect(leftHalfRect.minX == left.minX + 8)
    #expect(leftHalfRect.minY == left.minY + 8)
    #expect(leftHalfRect.height == left.height - 16)
    #expect(rightHalfRect.maxX == left.maxX - 8)
    #expect(rightHalfRect.minX - leftHalfRect.maxX == 8)

    let leftThirdRect = Layout.snapped(to: left, leftThird, options: opts)
    let rightTwoThirdsRect = Layout.snapped(to: left, Snap(side: .right, fractionIndex: 2), options: opts)
    #expect(rightTwoThirdsRect.minX - leftThirdRect.maxX == 8)
}

@Test func windowGapSupportsDetectSnapCyclingAndCrossScreenCarry() {
    let opts = LayoutOptions(gap: 12)
    var window = CGRect(x: 300, y: 200, width: 900, height: 600)
    var seen: [Snap?] = []
    for _ in 0..<4 {
        let placement = Layout.place(window: window, screens: both, direction: .left, options: opts)!
        seen.append(placement.snap)
        window = placement.frame
        #expect(Layout.detectSnap(window: window, screen: left, options: opts) == placement.snap)
    }
    #expect(seen == [leftHalf, leftThird, leftTwoThirds, leftHalf])

    // Carry snap across to right screen preserving gap
    let moved = Layout.place(window: window, screens: both, direction: .right, options: opts)!
    #expect(moved.snap == leftHalf)
    #expect(moved.frame == Layout.snapped(to: right, leftHalf, options: opts))
}

@Test func maximizeRespectsApplyGapToMaximizeOption() {
    let window = CGRect(x: 300, y: 200, width: 900, height: 600)
    let withGap = Layout.maximize(window: window, screens: both, options: LayoutOptions(gap: 10, applyGapToMaximize: true))
    #expect(withGap?.frame == CGRect(x: 10, y: 35, width: 1900, height: 1035))

    let flush = Layout.maximize(window: window, screens: both, options: LayoutOptions(gap: 10, applyGapToMaximize: false))
    #expect(flush?.frame == left)
}

@Test func widthCyclePresetsDriveSnapFractions() {
    let quarters = LayoutOptions(fractions: WidthCyclePreset.halfQuarterThreeQuarters.fractions)
    var window = CGRect(x: 300, y: 200, width: 900, height: 600)
    var widths: [CGFloat] = []
    for _ in 0..<3 {
        let placement = Layout.place(window: window, screens: [left], direction: .left, options: quarters)!
        widths.append(placement.frame.width)
        window = placement.frame
    }
    #expect(widths == [960, 480, 1440])

    let halfOnly = LayoutOptions(fractions: WidthCyclePreset.halfOnly.fractions)
    let first = Layout.place(window: CGRect(x: 300, y: 200, width: 900, height: 600), screens: [left], direction: .left, options: halfOnly)!
    let second = Layout.place(window: first.frame, screens: [left], direction: .left, options: halfOnly)!
    #expect(first.frame.width == 960)
    #expect(second.frame.width == 960)
}

@Test func snapEdgeFirstSnapsBeforeCrossingDisplays() {
    let opts = LayoutOptions(crossingMode: .snapEdgeFirst)
    let start = CGRect(x: 300, y: 200, width: 900, height: 600)

    // 1st press right: snaps to right half of left display (stays on left display)
    let step1 = Layout.place(window: start, screens: both, direction: .right, options: opts)!
    #expect(step1.snap == rightHalf)
    #expect(step1.frame == Layout.snapped(to: left, rightHalf, options: opts))

    // 2nd press right: crosses onto right display, snapped to its left half
    let step2 = Layout.place(window: step1.frame, screens: both, direction: .right, options: opts)!
    #expect(step2.snap == leftHalf)
    #expect(step2.frame == Layout.snapped(to: right, leftHalf, options: opts))

    // 3rd press right: snaps to right half of right display
    let step3 = Layout.place(window: step2.frame, screens: both, direction: .right, options: opts)!
    #expect(step3.snap == rightHalf)
    #expect(step3.frame == Layout.snapped(to: right, rightHalf, options: opts))

    // 4th press right (outer edge): cycles to right 1/3 on right display
    let step4 = Layout.place(window: step3.frame, screens: both, direction: .right, options: opts)!
    #expect(step4.snap == Snap(side: .right, fractionIndex: 1))
}

@Test func preserveSnapFalseUsesProportionalCrossScreenMove() {
    let opts = LayoutOptions(preserveSnapAcrossDisplays: false)
    let snappedWindow = Layout.snapped(to: left, leftHalf)
    let moved = Layout.place(window: snappedWindow, screens: both, direction: .right, options: opts)!
    #expect(moved.snap == nil)
    #expect(moved.frame == CGRect(x: 1920, y: 25, width: 864, height: 1050))
}

@Test func currentScreenOnlySnapsAndCyclesInnerScreenEdges() {
    let opts = LayoutOptions(crossingMode: .currentScreenOnly)
    let start = CGRect(x: 300, y: 200, width: 900, height: 600)

    // ⌥⌘→ on Screen 1 snaps to Screen 1 Right ½ (does NOT jump to Screen 2)
    let step1 = Layout.place(window: start, screens: both, direction: .right, options: opts)!
    #expect(step1.snap == rightHalf)
    #expect(step1.frame == Layout.snapped(to: left, rightHalf, options: opts))

    // 2nd ⌥⌘→ cycles to Screen 1 Right ⅓
    let step2 = Layout.place(window: step1.frame, screens: both, direction: .right, lastSnap: step1.snap, options: opts)!
    #expect(step2.snap == Snap(side: .right, fractionIndex: 1))
    #expect(step2.frame.maxX == left.maxX)

    // 3rd ⌥⌘→ cycles to Screen 1 Right ⅔
    let step3 = Layout.place(window: step2.frame, screens: both, direction: .right, lastSnap: step2.snap, options: opts)!
    #expect(step3.snap == Snap(side: .right, fractionIndex: 2))
    #expect(step3.frame.maxX == left.maxX)
}

@Test func moveDisplayPreservesSnapAndMaximizedState() {
    let opts = LayoutOptions(crossingMode: .currentScreenOnly, preserveSnapAcrossDisplays: true)
    let rightThird = Snap(side: .right, fractionIndex: 1)
    let start = Layout.snapped(to: left, rightThird, options: opts)

    let crossed = Layout.moveDisplay(window: start, screens: both, direction: .right, lastSnap: rightThird, options: opts)!
    #expect(crossed.snap == rightThird)
    #expect(crossed.frame == Layout.snapped(to: right, rightThird, options: opts))

    let maxStart = Layout.maximizedFrame(for: left, options: opts)
    let crossedMax = Layout.moveDisplay(window: maxStart, screens: both, direction: .right, options: opts)!
    #expect(crossedMax.frame == Layout.maximizedFrame(for: right, options: opts))
}

@Test func placeVerticalComposesQuartersFromHorizontalSnap() {
    let opts = LayoutOptions(gap: 8, crossingMode: .currentScreenOnly)
    let rightHalfFrame = Layout.snapped(to: left, rightHalf, options: opts)

    let topRight = Layout.placeVertical(window: rightHalfFrame, screens: both, edge: .top, lastSnap: rightHalf, options: opts)!
    #expect(topRight.snap == Snap(side: .right, fractionIndex: 0, vertical: .top))
    #expect(topRight.frame.minX == rightHalfFrame.minX)
    #expect(topRight.frame.width == rightHalfFrame.width)
    #expect(topRight.frame.minY == left.minY + 8)

    let bottomRight = Layout.placeVertical(window: topRight.frame, screens: both, edge: .bottom, lastSnap: topRight.snap, options: opts)!
    #expect(bottomRight.snap == Snap(side: .right, fractionIndex: 0, vertical: .bottom))
    #expect(bottomRight.frame.minY == topRight.frame.maxY + 8)
    #expect(bottomRight.frame.maxY == left.maxY - 8)
}
