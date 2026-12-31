import AppKit
import Carbon.HIToolbox
import ServiceManagement
import WindowGeometry

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let hotKeys = HotKeys()
    private let mover = WindowMover()
    private lazy var magneticSnap = MagneticSnapController(mover: mover)
    private lazy var preferencesStore = PreferencesStore(mover: mover)
    private lazy var preferencesWindowController = PreferencesWindowController(store: preferencesStore)

    private var statusItem: NSStatusItem?
    private var shortcutSummaryItems: [PaneAction: NSMenuItem] = [:]
    private let hotKeyWarningItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let setupItem = NSMenuItem(title: "", action: #selector(handleSetupAction), keyEquivalent: "")
    private let installShortcutItem = NSMenuItem(title: "Install Helper Shortcut…", action: #selector(installHelperShortcut), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private var latestBridgeStatus: BridgeStatus = .needsAutomationPermission(denied: false)

    func applicationDidFinishLaunching(_ notification: Notification) {
        preferencesStore.onSettingsChanged = { [weak self] updated in
            guard let self else { return }
            self.mover.updateSettings(updated)
            self.magneticSnap.updateSettings(updated)
            self.applyMenuBarVisibility(updated.showMenuBarIcon)
            if self.preferencesStore.recordingAction == nil {
                self.reregisterHotKeys(using: updated)
            }
            self.updateShortcutMenuLabels(using: updated)
        }

        preferencesStore.onRecordingChanged = { [weak self] isRecording in
            guard let self else { return }
            if isRecording {
                self.hotKeys.unregisterAll()
            } else {
                self.reregisterHotKeys(using: self.preferencesStore.settings)
            }
        }

        installStatusItem()
        let initialSettings = preferencesStore.settings
        mover.updateSettings(initialSettings)
        magneticSnap.start(settings: initialSettings)
        reregisterHotKeys(using: initialSettings)
        updateShortcutMenuLabels(using: initialSettings)
        applyMenuBarVisibility(initialSettings.showMenuBarIcon)
        latestBridgeStatus = mover.bridgeStatus

        if CommandLine.arguments.contains("--open-preferences") || !latestBridgeStatus.isReady {
            openPreferences()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPreferences()
        return true
    }

    private func reregisterHotKeys(using settings: PaneShiftSettings) {
        let errors = hotKeys.reregister(settings: settings) { [weak self] action in
            guard let self else { return }
            if self.preferencesWindowController.isVisibleAndActive {
                self.preferencesStore.applyDemoAction(action)
                return
            }
            switch action {
            case .moveLeft: self.mover.move(.left)
            case .moveRight: self.mover.move(.right)
            case .snapTop: self.mover.snapVertical(.top)
            case .snapBottom: self.mover.snapVertical(.bottom)
            case .maximize: self.mover.maximize()
            case .moveLeftMaximize: self.mover.moveDisplay(.left)
            case .moveRightMaximize: self.mover.moveDisplay(.right)
            }
        }
        preferencesStore.registrationErrors = errors

        if errors.isEmpty {
            hotKeyWarningItem.isHidden = true
        } else {
            let failedLabels = PaneAction.allCases
                .filter { errors[$0] != nil }
                .compactMap { settings.combo(for: $0)?.compactLabel ?? $0.title }
            hotKeyWarningItem.title = "Shortcut conflict: \(failedLabels.joined(separator: ", "))"
            hotKeyWarningItem.isHidden = false
        }
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "PaneShift"
        item.button?.image = StatusIcon.image()

        let menu = NSMenu()
        menu.delegate = self

        let prefsItem = NSMenuItem(title: "Preferences…", action: #selector(openPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)
        menu.addItem(.separator())

        for action in PaneAction.allCases {
            let summaryItem = disabled("")
            shortcutSummaryItems[action] = summaryItem
            menu.addItem(summaryItem)
        }

        hotKeyWarningItem.isEnabled = false
        hotKeyWarningItem.isHidden = true
        menu.addItem(hotKeyWarningItem)

        menu.addItem(.separator())
        setupItem.target = self
        menu.addItem(setupItem)
        installShortcutItem.target = self
        menu.addItem(installShortcutItem)
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(disabled(BuildInfo.displayString))
        menu.addItem(NSMenuItem(title: "Quit PaneShift", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    private func updateShortcutMenuLabels(using settings: PaneShiftSettings) {
        let cycle = settings.widthCycle.title
        for action in PaneAction.allCases {
            let prefix = settings.combo(for: action)?.compactLabel ?? "Not set"
            let desc: String
            switch action {
            case .moveLeft: desc = "Snap left (\(cycle))"
            case .moveRight: desc = "Snap right (\(cycle))"
            default: desc = action.menuDescription
            }
            shortcutSummaryItems[action]?.title = "\(prefix)   \(desc)"
        }
    }

    private func applyMenuBarVisibility(_ visible: Bool) {
        statusItem?.isVisible = visible
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        updateShortcutMenuLabels(using: preferencesStore.settings)

        let status = mover.bridgeStatus
        latestBridgeStatus = status
        preferencesStore.bridgeStatus = status
        switch status {
        case .ready:
            setupItem.title = "Shortcuts Bridge Ready"
            setupItem.isEnabled = false
            installShortcutItem.isHidden = true
        case .needsAutomationPermission(let denied):
            setupItem.title = denied ? "Open Automation Settings…" : "Allow Shortcuts Automation…"
            setupItem.isEnabled = true
            installShortcutItem.isHidden = false
        case .needsShortcutInstall:
            setupItem.title = "Shortcuts Automation Granted"
            setupItem.isEnabled = false
            installShortcutItem.isHidden = false
        case .unavailable(let reason):
            setupItem.title = "Setup Unavailable: \(reason)"
            setupItem.isEnabled = false
            installShortcutItem.isHidden = false
        }
        let loginEnabled = SMAppService.mainApp.status == .enabled
        loginItem.state = loginEnabled ? .on : .off
        preferencesStore.launchAtLogin = loginEnabled
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    @objc func openPreferences() {
        preferencesWindowController.showAndActivate()
    }

    @objc private func handleSetupAction() {
        preferencesStore.performPrimaryBridgeAction()
    }

    @objc private func installHelperShortcut() {
        preferencesStore.installHelperShortcut()
    }

    @objc private func toggleLaunchAtLogin() {
        preferencesStore.setLaunchAtLogin(SMAppService.mainApp.status != .enabled)
        if let message = preferencesStore.launchAtLoginError {
            let alert = NSAlert()
            alert.messageText = "Could not change Launch at Login"
            alert.informativeText = message
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
