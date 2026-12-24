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

    var onSettingsChanged: ((PaneShiftSettings) -> Void)?

    private let userDefaults: UserDefaults
    private let storageKey: String
    private let mover: WindowMover

    init(
        mover: WindowMover,
        userDefaults: UserDefaults = .standard,
        storageKey: String = "local.alexwait.PaneShift.settings.v1"
    ) {
        self.mover = mover
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        self.settings = PaneShiftSettings.load(from: userDefaults, key: storageKey)
        refreshSystemStatus()
    }

    func resetDefaults() {
        settings = .defaults
    }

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
