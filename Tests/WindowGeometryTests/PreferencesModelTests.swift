import Foundation
import Testing
@testable import WindowGeometry

@Test func defaultSettingsContainAllFivePaneActions() {
    let defaults = PaneShiftSettings.defaults
    #expect(defaults.windowGap == 0)
    #expect(defaults.widthCycle == .halfThirdTwoThirds)
    #expect(defaults.crossingMode == .currentScreenOnly)
    #expect(defaults.preserveSnapAcrossDisplays)
    #expect(!defaults.maximizeOnCrossDisplay)
    #expect(defaults.applyGapToMaximize)
    #expect(defaults.maximizeRestoresPreviousFrame)
    #expect(defaults.playBeepOnUnavailableMove)
    #expect(defaults.showMenuBarIcon)
    #expect(defaults.magneticSnapEnabled)
    #expect(defaults.fuseDragModifier == .shift)

    #expect(defaults.combo(for: .moveLeft)?.tokens == ["⌥", "⌘", "←"])
    #expect(defaults.combo(for: .moveRight)?.tokens == ["⌥", "⌘", "→"])
    #expect(defaults.combo(for: .snapTop)?.tokens == ["⌥", "⌘", "↑"])
    #expect(defaults.combo(for: .snapBottom)?.tokens == ["⌥", "⌘", "↓"])
    #expect(defaults.combo(for: .maximize)?.tokens == ["⌥", "⌘", "F"])
    #expect(defaults.combo(for: .moveLeftMaximize)?.tokens == ["⌃", "⌥", "⌘", "←"])
    #expect(defaults.combo(for: .moveRightMaximize)?.tokens == ["⌃", "⌥", "⌘", "→"])
}

@Test func settingsRoundTripThroughUserDefaults() throws {
    let suiteName = "local.alexwait.PaneShift.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defer { defaults.removePersistentDomain(forName: suiteName) }

    var settings = PaneShiftSettings.defaults
    settings.windowGap = 8
    settings.widthCycle = .halfQuarterThreeQuarters
    settings.crossingMode = .snapEdgeFirst
    settings.preserveSnapAcrossDisplays = false
    settings.playBeepOnUnavailableMove = false
    settings.shortcuts[.maximize] = KeyCombo(keyCode: KeyCombo.keyUpArrow, modifiers: KeyCombo.cmdMask | KeyCombo.optionMask)

    settings.save(to: defaults)
    let loaded = PaneShiftSettings.load(from: defaults)
    #expect(loaded == settings)
    #expect(loaded.combo(for: .maximize)?.compactLabel == "⌥⌘↑")
}

@Test func windowGapIsClampedToSupportedRange() {
    let tooHigh = PaneShiftSettings(
        shortcuts: PaneShiftSettings.defaults.shortcuts,
        windowGap: 99,
        widthCycle: .halfThirdTwoThirds,
        crossingMode: .moveScreenFirst,
        preserveSnapAcrossDisplays: true,
        applyGapToMaximize: true,
        maximizeRestoresPreviousFrame: true,
        playBeepOnUnavailableMove: true,
        showMenuBarIcon: true
    )
    let tooLow = PaneShiftSettings(
        shortcuts: PaneShiftSettings.defaults.shortcuts,
        windowGap: -4,
        widthCycle: .halfThirdTwoThirds,
        crossingMode: .moveScreenFirst,
        preserveSnapAcrossDisplays: true,
        applyGapToMaximize: true,
        maximizeRestoresPreviousFrame: true,
        playBeepOnUnavailableMove: true,
        showMenuBarIcon: true
    )
    #expect(tooHigh.windowGap == PaneShiftSettings.maxWindowGap)
    #expect(tooLow.windowGap == PaneShiftSettings.minWindowGap)
}

@Test func keyComboFormatsModifiersAndSpecialKeysInAppleOrder() throws {
    let allMods = KeyCombo.cmdMask | KeyCombo.shiftMask | KeyCombo.optionMask | KeyCombo.controlMask
    let combo = KeyCombo(keyCode: 122, modifiers: allMods) // F1
    #expect(combo.tokens == ["⌃", "⌥", "⇧", "⌘", "F1"])
    #expect(combo.compactLabel == "⌃⌥⇧⌘F1")
    #expect(combo.hasModifier)

    let bareKey = KeyCombo(keyCode: KeyCombo.keyF, modifiers: 0)
    #expect(!bareKey.hasModifier)

    let data = try JSONEncoder().encode(combo)
    let decoded = try JSONDecoder().decode(KeyCombo.self, from: data)
    #expect(decoded == combo)
}

@Test func conflictingActionDetectsDuplicateAcrossOtherActionsOnly() {
    var settings = PaneShiftSettings.defaults
    let moveLeftCombo = KeyCombo.defaultCombo(for: .moveLeft)

    #expect(settings.conflictingAction(for: moveLeftCombo, excluding: .moveLeft) == nil)
    #expect(settings.conflictingAction(for: moveLeftCombo, excluding: .maximize) == .moveLeft)

    settings.shortcuts.removeValue(forKey: .moveLeft)
    #expect(settings.combo(for: .moveLeft) == nil)
    #expect(settings.conflictingAction(for: moveLeftCombo, excluding: .maximize) == nil)
}
