import CoreGraphics
import Foundation

public enum PaneAction: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case moveLeft
    case moveRight
    case snapTop
    case snapBottom
    case maximize
    case moveLeftMaximize
    case moveRightMaximize

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .moveLeft: return "Snap Left"
        case .moveRight: return "Snap Right"
        case .snapTop: return "Snap Top / Quarter"
        case .snapBottom: return "Snap Bottom / Quarter"
        case .maximize: return "Maximize Window"
        case .moveLeftMaximize: return "Move to Left Display"
        case .moveRightMaximize: return "Move to Right Display"
        }
    }

    public var menuDescription: String {
        switch self {
        case .moveLeft: return "Snap left (½ → ⅓ → ⅔)"
        case .moveRight: return "Snap right (½ → ⅓ → ⅔)"
        case .snapTop: return "Snap top half / top quarter"
        case .snapBottom: return "Snap bottom half / bottom quarter"
        case .maximize: return "Maximize / restore"
        case .moveLeftMaximize: return "Move to left display"
        case .moveRightMaximize: return "Move to right display"
        }
    }
}

/// Platform-independent Carbon key code + modifier mask representation for global hotkeys.
public struct KeyCombo: Codable, Equatable, Hashable, Sendable {
    public static let cmdMask = 256       // cmdKey
    public static let shiftMask = 512     // shiftKey
    public static let optionMask = 2048   // optionKey
    public static let controlMask = 4096  // controlKey

    public static let keyLeftArrow = 123
    public static let keyRightArrow = 124
    public static let keyDownArrow = 125
    public static let keyUpArrow = 126
    public static let keyF = 3

    public let keyCode: Int
    public let modifiers: Int

    public init(keyCode: Int, modifiers: Int) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Individual macOS keycap tokens in standard Apple order: ⌃ ⌥ ⇧ ⌘ Key.
    public var tokens: [String] {
        var result: [String] = []
        if (modifiers & Self.controlMask) != 0 { result.append("⌃") }
        if (modifiers & Self.optionMask) != 0 { result.append("⌥") }
        if (modifiers & Self.shiftMask) != 0 { result.append("⇧") }
        if (modifiers & Self.cmdMask) != 0 { result.append("⌘") }
        result.append(Self.keySymbol(for: keyCode))
        return result
    }

    public var compactLabel: String {
        tokens.joined()
    }

    public var hasModifier: Bool {
        (modifiers & (Self.cmdMask | Self.optionMask | Self.controlMask | Self.shiftMask)) != 0
    }

    public static func defaultCombo(for action: PaneAction) -> KeyCombo {
        let move = cmdMask | optionMask
        let cross = cmdMask | optionMask | controlMask
        switch action {
        case .moveLeft: return KeyCombo(keyCode: keyLeftArrow, modifiers: move)
        case .moveRight: return KeyCombo(keyCode: keyRightArrow, modifiers: move)
        case .snapTop: return KeyCombo(keyCode: keyUpArrow, modifiers: move)
        case .snapBottom: return KeyCombo(keyCode: keyDownArrow, modifiers: move)
        case .maximize: return KeyCombo(keyCode: keyF, modifiers: move)
        case .moveLeftMaximize: return KeyCombo(keyCode: keyLeftArrow, modifiers: cross)
        case .moveRightMaximize: return KeyCombo(keyCode: keyRightArrow, modifiers: cross)
        }
    }

    public static func keySymbol(for keyCode: Int) -> String {
        switch keyCode {
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        case 36: return "↩"
        case 48: return "⇥"
        case 49: return "Space"
        case 51: return "⌫"
        case 53: return "⎋"
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 22: return "6"
        case 23: return "5"
        case 24: return "="
        case 25: return "9"
        case 26: return "7"
        case 27: return "-"
        case 28: return "8"
        case 29: return "0"
        case 30: return "]"
        case 31: return "O"
        case 32: return "U"
        case 33: return "["
        case 34: return "I"
        case 35: return "P"
        case 37: return "L"
        case 38: return "J"
        case 39: return "'"
        case 40: return "K"
        case 41: return ";"
        case 42: return "\\"
        case 43: return ","
        case 44: return "/"
        case 45: return "N"
        case 46: return "M"
        case 47: return "."
        case 50: return "`"
        case 115: return "↖"
        case 116: return "⇞"
        case 117: return "⌦"
        case 119: return "↘"
        case 121: return "⇟"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        default: return "#\(keyCode)"
        }
    }
}

public enum WidthCyclePreset: String, CaseIterable, Codable, Sendable, Identifiable {
    case halfThirdTwoThirds
    case halfTwoThirdsThird
    case halfQuarterThreeQuarters
    case halfOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .halfThirdTwoThirds: return "½ → ⅓ → ⅔"
        case .halfTwoThirdsThird: return "½ → ⅔ → ⅓"
        case .halfQuarterThreeQuarters: return "½ → ¼ → ¾"
        case .halfOnly: return "½ only"
        }
    }

    public var fractions: [CGFloat] {
        switch self {
        case .halfThirdTwoThirds: return [1.0 / 2, 1.0 / 3, 2.0 / 3]
        case .halfTwoThirdsThird: return [1.0 / 2, 2.0 / 3, 1.0 / 3]
        case .halfQuarterThreeQuarters: return [1.0 / 2, 1.0 / 4, 3.0 / 4]
        case .halfOnly: return [1.0 / 2]
        }
    }
}

public enum MultiMonitorCrossingMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case currentScreenOnly
    case snapEdgeFirst
    case moveScreenFirst

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .currentScreenOnly: return "Snap & cycle on current display (⌃⌥⌘←/→ crosses)"
        case .snapEdgeFirst: return "Snap to screen edge before crossing"
        case .moveScreenFirst: return "Move to next display first"
        }
    }
}

public enum FuseDragModifier: String, CaseIterable, Codable, Sendable, Identifiable {
    case shift
    case option
    case control

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .shift: return "⇧ Shift"
        case .option: return "⌥ Option"
        case .control: return "⌃ Control"
        }
    }
}

public struct PaneShiftSettings: Codable, Equatable, Sendable {
    public var shortcuts: [PaneAction: KeyCombo]
    public var windowGap: Int
    public var widthCycle: WidthCyclePreset
    public var crossingMode: MultiMonitorCrossingMode
    public var preserveSnapAcrossDisplays: Bool
    public var maximizeOnCrossDisplay: Bool
    public var applyGapToMaximize: Bool
    public var maximizeRestoresPreviousFrame: Bool
    public var playBeepOnUnavailableMove: Bool
    public var showMenuBarIcon: Bool
    public var magneticSnapEnabled: Bool
    public var fuseDragModifier: FuseDragModifier

    public static let minWindowGap = 0
    public static let maxWindowGap = 16
    public static let defaultStorageKey = "local.alexwait.PaneShift.settings.v2"

    public static var defaults: PaneShiftSettings {
        var map: [PaneAction: KeyCombo] = [:]
        for action in PaneAction.allCases {
            map[action] = KeyCombo.defaultCombo(for: action)
        }
        return PaneShiftSettings(
            shortcuts: map,
            windowGap: 0,
            widthCycle: .halfThirdTwoThirds,
            crossingMode: .currentScreenOnly,
            preserveSnapAcrossDisplays: true,
            maximizeOnCrossDisplay: false,
            applyGapToMaximize: true,
            maximizeRestoresPreviousFrame: true,
            playBeepOnUnavailableMove: true,
            showMenuBarIcon: true,
            magneticSnapEnabled: true,
            fuseDragModifier: .shift
        )
    }

    public init(
        shortcuts: [PaneAction: KeyCombo],
        windowGap: Int,
        widthCycle: WidthCyclePreset,
        crossingMode: MultiMonitorCrossingMode,
        preserveSnapAcrossDisplays: Bool,
        maximizeOnCrossDisplay: Bool = false,
        applyGapToMaximize: Bool,
        maximizeRestoresPreviousFrame: Bool,
        playBeepOnUnavailableMove: Bool,
        showMenuBarIcon: Bool,
        magneticSnapEnabled: Bool = true,
        fuseDragModifier: FuseDragModifier = .shift
    ) {
        self.shortcuts = shortcuts
        self.windowGap = min(max(windowGap, Self.minWindowGap), Self.maxWindowGap)
        self.widthCycle = widthCycle
        self.crossingMode = crossingMode
        self.preserveSnapAcrossDisplays = preserveSnapAcrossDisplays
        self.maximizeOnCrossDisplay = maximizeOnCrossDisplay
        self.applyGapToMaximize = applyGapToMaximize
        self.maximizeRestoresPreviousFrame = maximizeRestoresPreviousFrame
        self.playBeepOnUnavailableMove = playBeepOnUnavailableMove
        self.showMenuBarIcon = showMenuBarIcon
        self.magneticSnapEnabled = magneticSnapEnabled
        self.fuseDragModifier = fuseDragModifier
    }

    public func combo(for action: PaneAction) -> KeyCombo? {
        shortcuts[action]
    }

    /// Returns another action already bound to `combo`, if any.
    public func conflictingAction(for combo: KeyCombo, excluding action: PaneAction) -> PaneAction? {
        for other in PaneAction.allCases where other != action {
            if shortcuts[other] == combo {
                return other
            }
        }
        return nil
    }

    public static func load(from defaults: UserDefaults, key: String = PaneShiftSettings.defaultStorageKey) -> PaneShiftSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(PaneShiftSettings.self, from: data)
        else {
            return .defaults
        }
        return decoded
    }

    public func save(to defaults: UserDefaults, key: String = PaneShiftSettings.defaultStorageKey) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: key)
        }
    }
}
