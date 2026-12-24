import AppKit
import Combine
import Foundation
import ServiceManagement
import WindowGeometry

@MainActor
final class PreferencesStore: ObservableObject {
    @Published var settings: PaneShiftSettings {
        didSet {
            guard settings != oldValue else { return }
            settings.save(to: userDefaults, key: storageKey)
            onSettingsChanged?(settings)
        }
    }

    @Published var bridgeStatus: BridgeStatus = .needsAutomationPermission(denied: false)
    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginError: String?

    // Hotkey recording & inline conflict/registration feedback
    @Published var recordingAction: PaneAction?
    @Published var shortcutFeedback: [PaneAction: String] = [:]
    @Published var registrationErrors: [PaneAction: String] = [:]

    var onSettingsChanged: ((PaneShiftSettings) -> Void)?
    var onRecordingChanged: ((Bool) -> Void)?

    private let userDefaults: UserDefaults
    private let storageKey: String
    private let mover: WindowMover
    private var keyMonitor: Any?
    private var statusTimer: Timer?
    private var appActiveObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?

    @Published var connectedScreenAspects: [CGFloat] = [16.0 / 10.0, 16.0 / 10.0]

    init(
        mover: WindowMover,
        userDefaults: UserDefaults = .standard,
        storageKey: String = "local.alexwait.PaneShift.settings.v1"
    ) {
        self.mover = mover
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        self.settings = PaneShiftSettings.load(from: userDefaults, key: storageKey)
        refreshScreenLayout()
        refreshSystemStatus()
    }

    deinit {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        statusTimer?.invalidate()
        if let appActiveObserver {
            NotificationCenter.default.removeObserver(appActiveObserver)
        }
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    func startStatusPolling() {
        refreshScreenLayout()
        refreshSystemStatus()

        if statusTimer == nil {
            statusTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshSystemStatus()
                }
            }
        }
        if appActiveObserver == nil {
            appActiveObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshSystemStatus()
                    self?.refreshScreenLayout()
                }
            }
        }
        if screenObserver == nil {
            screenObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshScreenLayout()
                }
            }
        }
    }

    func stopStatusPolling() {
        statusTimer?.invalidate()
        statusTimer = nil
        if let appActiveObserver {
            NotificationCenter.default.removeObserver(appActiveObserver)
            self.appActiveObserver = nil
        }
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
    }

    func refreshScreenLayout() {
        let sorted = WindowInspector.screenMetrics()
            .sorted { ($0.fullFrame.minX, $0.fullFrame.minY) < ($1.fullFrame.minX, $1.fullFrame.minY) }
        if sorted.count >= 2 {
            connectedScreenAspects = sorted.prefix(3).map { screen in
                let raw = screen.fullFrame.width / max(1, screen.fullFrame.height)
                return min(max(raw, 1.2), 2.2)
            }
        } else {
            // Single-display MacBooks still get the iconic 2-display multi-monitor flow illustration
            connectedScreenAspects = [16.0 / 10.0, 16.0 / 10.0]
        }
    }

    func resetDefaults() {
        stopRecording()
        shortcutFeedback.removeAll()
        settings = .defaults
    }

    // MARK: - Shortcut Recording

    func toggleRecording(for action: PaneAction) {
        if recordingAction == action {
            stopRecording()
        } else {
            startRecording(for: action)
        }
    }

    func startRecording(for action: PaneAction) {
        let wasRecording = recordingAction != nil
        shortcutFeedback[action] = nil
        recordingAction = action

        if !wasRecording {
            onRecordingChanged?(true)
        }

        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, let activeAction = self.recordingAction else {
                    return event
                }
                self.handleRecordedKeyEvent(event, for: activeAction)
                return nil
            }
        }
    }

    func stopRecording() {
        guard recordingAction != nil || keyMonitor != nil else { return }
        recordingAction = nil
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        onRecordingChanged?(false)
    }

    @discardableResult
    func setShortcut(_ combo: KeyCombo?, for action: PaneAction) -> String? {
        guard let combo else {
            shortcutFeedback[action] = nil
            settings.shortcuts.removeValue(forKey: action)
            return nil
        }

        guard combo.hasModifier else {
            let msg = "Include at least one modifier key (⌘, ⌥, ⌃, or ⇧)."
            shortcutFeedback[action] = msg
            return msg
        }

        if let conflict = settings.conflictingAction(for: combo, excluding: action) {
            let msg = "Already assigned to \(conflict.title)."
            shortcutFeedback[action] = msg
            return msg
        }

        shortcutFeedback[action] = nil
        settings.shortcuts[action] = combo
        return nil
    }

    func inlineError(for action: PaneAction) -> String? {
        shortcutFeedback[action] ?? registrationErrors[action]
    }

    private func handleRecordedKeyEvent(_ event: NSEvent, for action: PaneAction) {
        let keyCode = Int(event.keyCode)
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])

        // Esc cancels recording without changing the shortcut
        if keyCode == 53 && flags.isEmpty {
            shortcutFeedback[action] = nil
            stopRecording()
            return
        }

        // Backspace or Forward Delete without modifiers clears the shortcut
        if (keyCode == 51 || keyCode == 117) && flags.isEmpty {
            _ = setShortcut(nil, for: action)
            stopRecording()
            return
        }

        let combo = KeyCombo(
            keyCode: keyCode,
            modifiers: Self.carbonModifiers(from: flags)
        )
        if setShortcut(combo, for: action) == nil {
            stopRecording()
        }
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> Int {
        var mask = 0
        if flags.contains(.command) { mask |= KeyCombo.cmdMask }
        if flags.contains(.option) { mask |= KeyCombo.optionMask }
        if flags.contains(.control) { mask |= KeyCombo.controlMask }
        if flags.contains(.shift) { mask |= KeyCombo.shiftMask }
        return mask
    }

    // MARK: - System Status & Launch at Login

    func refreshSystemStatus() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
        let currentMover = mover
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let status = currentMover.bridgeStatus
            DispatchQueue.main.async {
                self?.bridgeStatus = status
            }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            launchAtLoginError = error.localizedDescription
        }
    }

    func performPrimaryBridgeAction() {
        let currentStatus = bridgeStatus
        let currentMover = mover
        switch currentStatus {
        case .ready:
            refreshSystemStatus()
        case .needsAutomationPermission(let denied):
            if denied {
                currentMover.openAutomationSettings()
            } else {
                DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                    let updated = currentMover.requestAutomationPermission()
                    DispatchQueue.main.async {
                        self?.bridgeStatus = updated
                        if case .needsShortcutInstall = updated {
                            _ = currentMover.installHelperShortcut()
                        }
                    }
                }
            }
        case .needsShortcutInstall:
            _ = currentMover.installHelperShortcut()
        case .unavailable:
            currentMover.openAutomationSettings()
        }
    }

    func installHelperShortcut() {
        _ = mover.installHelperShortcut()
    }

    func openAutomationSettings() {
        mover.openAutomationSettings()
    }
}
