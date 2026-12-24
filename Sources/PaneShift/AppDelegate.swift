import AppKit
import Carbon.HIToolbox
import ServiceManagement
import WindowGeometry

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let hotKeys = HotKeys()
    private let mover = WindowMover()
    private lazy var preferencesStore = PreferencesStore(mover: mover)
    private lazy var preferencesWindowController = PreferencesWindowController(store: preferencesStore)

    private var statusItem: NSStatusItem?
    private let setupItem = NSMenuItem(title: "", action: #selector(handleSetupAction), keyEquivalent: "")
    private let installShortcutItem = NSMenuItem(title: "Install Helper Shortcut…", action: #selector(installHelperShortcut), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private var failedHotKeys: [String] = []
    private var latestBridgeStatus: BridgeStatus = .needsAutomationPermission(denied: false)

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = preferencesStore.settings
        for action in PaneAction.allCases {
            let combo = settings.combo(for: action)
            let ok = hotKeys.register(keyCode: combo.keyCode, modifiers: combo.modifiers) { [mover] in
                switch action {
                case .moveLeft: mover.move(.left)
                case .moveRight: mover.move(.right)
                case .maximize: mover.maximize()
                case .moveLeftMaximize: mover.maximize(.left)
                case .moveRightMaximize: mover.maximize(.right)
                }
            }
            if !ok {
                failedHotKeys.append(combo.compactLabel)
            }
        }

        preferencesStore.onSettingsChanged = { [weak self] updated in
            self?.applyMenuBarVisibility(updated.showMenuBarIcon)
        }

        installStatusItem()
        applyMenuBarVisibility(settings.showMenuBarIcon)
        latestBridgeStatus = mover.bridgeStatus

        if CommandLine.arguments.contains("--open-preferences") {
            openPreferences()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPreferences()
        return true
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

        let settings = preferencesStore.settings
        for action in PaneAction.allCases {
            let combo = settings.combo(for: action)
            menu.addItem(disabled("\(combo.compactLabel)   \(action.menuDescription)"))
        }
        if !failedHotKeys.isEmpty {
            menu.addItem(disabled("Could not register \(failedHotKeys.joined(separator: ", "))"))
        }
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

    private func applyMenuBarVisibility(_ visible: Bool) {
        statusItem?.isVisible = visible
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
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
