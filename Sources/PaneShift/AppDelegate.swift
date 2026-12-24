import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let hotKeys = HotKeys()
    private let mover = WindowMover()
    private var statusItem: NSStatusItem?
    private let setupItem = NSMenuItem(title: "", action: #selector(handleSetupAction), keyEquivalent: "")
    private let installShortcutItem = NSMenuItem(title: "Install Helper Shortcut…", action: #selector(installHelperShortcut), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private var failedHotKeys: [String] = []
    private var latestBridgeStatus: BridgeStatus = .needsAutomationPermission(denied: false)

    func applicationDidFinishLaunching(_ notification: Notification) {
        let move = cmdKey | optionKey
        let maximize = cmdKey | optionKey | controlKey
        let bindings: [(String, Int, Int, () -> Void)] = [
            ("⌥⌘←", kVK_LeftArrow, move, { [mover] in mover.move(.left) }),
            ("⌥⌘→", kVK_RightArrow, move, { [mover] in mover.move(.right) }),
            ("⌃⌥⌘←", kVK_LeftArrow, maximize, { [mover] in mover.maximize(.left) }),
            ("⌃⌥⌘→", kVK_RightArrow, maximize, { [mover] in mover.maximize(.right) }),
            ("⌥⌘F", kVK_ANSI_F, move, { [mover] in mover.maximize() }),
        ]
        for (label, keyCode, modifiers, handler) in bindings
        where !hotKeys.register(keyCode: keyCode, modifiers: modifiers, handler: handler) {
            failedHotKeys.append(label)
        }

        installStatusItem()
        latestBridgeStatus = mover.bridgeStatus
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "PaneShift"
        item.button?.image = StatusIcon.image()

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(disabled("⌥⌘←   Move left, then ½ → ⅓ → ⅔"))
        menu.addItem(disabled("⌥⌘→   Move right, then ½ → ⅓ → ⅔"))
        menu.addItem(disabled("⌥⌘F   Maximize"))
        menu.addItem(disabled("⌃⌥⌘←   Maximize on the left screen"))
        menu.addItem(disabled("⌃⌥⌘→   Maximize on the right screen"))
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
        menu.addItem(NSMenuItem(title: "Quit PaneShift", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let status = mover.bridgeStatus
        latestBridgeStatus = status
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
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    @objc private func handleSetupAction() {
        switch latestBridgeStatus {
        case .needsAutomationPermission(let denied):
            if denied {
                mover.openAutomationSettings()
            } else {
                DispatchQueue.global(qos: .userInitiated).async { [mover] in
                    let updated = mover.requestAutomationPermission()
                    if case .needsShortcutInstall = updated {
                        DispatchQueue.main.async {
                            _ = mover.installHelperShortcut()
                        }
                    }
                }
            }
        case .needsShortcutInstall:
            _ = mover.installHelperShortcut()
        case .ready, .unavailable:
            break
        }
    }

    @objc private func installHelperShortcut() {
        _ = mover.installHelperShortcut()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change Launch at Login"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
