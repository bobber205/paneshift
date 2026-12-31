import CoreGraphics
import Foundation
import Testing
@testable import WindowGeometry

@Test func shortcutPayloadRoundsAndEncodesNegativeCoordinates() throws {
    let payload = ShortcutMovePayload(
        app: "Google Chrome",
        frame: CGRect(x: -1439.6, y: 25.4, width: 960.2, height: 1054.8)
    )
    #expect(payload.x == -1440)
    #expect(payload.y == 25)
    #expect(payload.w == 960)
    #expect(payload.h == 1055)

    let json = try payload.jsonString()
    let decoded = try JSONDecoder().decode(ShortcutMovePayload.self, from: Data(json.utf8))
    #expect(decoded == payload)
}

@Test func shortcutPayloadClampsNonPositiveDimensionsToAtLeastOne() {
    let payload = ShortcutMovePayload(
        app: "Finder",
        frame: CGRect(x: 0, y: 0, width: 0, height: -10)
    )
    #expect(payload.w == 1)
    #expect(payload.h == 1)
}

@Test func shortcutPayloadEncodesOptionalSourceBounds() throws {
    let payload = ShortcutMovePayload(
        app: "ChatGPT",
        frame: CGRect(x: 960, y: 30, width: 960, height: 975),
        sourceFrame: CGRect(x: 0, y: 30, width: 1920, height: 975)
    )
    #expect(payload.ox == 0)
    #expect(payload.oy == 30)
    #expect(payload.ow == 1920)
    #expect(payload.oh == 975)

    let json = try payload.jsonString()
    let decoded = try JSONDecoder().decode(ShortcutMovePayload.self, from: Data(json.utf8))
    #expect(decoded == payload)
}

@Test func fullScreenDetectorDistinguishesMaximizedFromNativeFullScreen() {
    let primary = ScreenMetrics(
        fullFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
        visibleFrame: CGRect(x: 0, y: 30, width: 1920, height: 969)
    )
    let secondary = ScreenMetrics(
        fullFrame: CGRect(x: 1920, y: 0, width: 1728, height: 1117),
        visibleFrame: CGRect(x: 1920, y: 32, width: 1728, height: 1085)
    )
    let screens = [primary, secondary]

    #expect(FullScreenDetector.isFullScreen(frame: primary.fullFrame, screens: screens))
    #expect(FullScreenDetector.isFullScreen(frame: secondary.fullFrame, screens: screens))
    #expect(!FullScreenDetector.isFullScreen(frame: primary.visibleFrame, screens: screens))
    #expect(!FullScreenDetector.isFullScreen(frame: secondary.visibleFrame, screens: screens))
}
