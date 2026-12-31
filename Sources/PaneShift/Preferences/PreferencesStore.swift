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
            syncDemoToSettingsChange(old: oldValue, new: settings)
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

    // Interactive demo sandbox state (driven by the real WindowGeometry.Layout engine)
    @Published var demoScreens: [CGRect] = []
    @Published var demoWindowFrame: CGRect = .zero
    @Published var demoActiveSnap: Snap?
    @Published var demoLastFeedback: String?
    private var demoPreMaximizeFrame: CGRect?
    private var demoIsMaximized: Bool = false

    private static let demoScreenHeight: CGFloat = 1000
    private static let demoGapScale: CGFloat = 4.5

    init(
        mover: WindowMover,
        userDefaults: UserDefaults = .standard,
        storageKey: String = PaneShiftSettings.defaultStorageKey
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
        let newAspects: [CGFloat]
        if sorted.count >= 2 {
            newAspects = sorted.prefix(3).map { screen in
                let raw = screen.fullFrame.width / max(1, screen.fullFrame.height)
                return min(max(raw, 1.2), 2.2)
            }
        } else {
            // Single-display MacBooks still get the iconic 2-display multi-monitor flow illustration
            newAspects = [16.0 / 10.0, 16.0 / 10.0]
        }

        if newAspects != connectedScreenAspects || demoScreens.isEmpty {
            connectedScreenAspects = newAspects
            rebuildDemoScreens()
        }
    }

    // MARK: - Interactive Demo Window (uses real WindowGeometry.Layout)

    private func demoLayoutOptions(for currentSettings: PaneShiftSettings? = nil) -> LayoutOptions {
        let s = currentSettings ?? settings
        return LayoutOptions(
            gap: CGFloat(s.windowGap) * Self.demoGapScale,
            fractions: s.widthCycle.fractions,
            crossingMode: s.crossingMode,
            preserveSnapAcrossDisplays: s.preserveSnapAcrossDisplays,
            maximizeOnCrossDisplay: s.maximizeOnCrossDisplay,
            applyGapToMaximize: s.applyGapToMaximize
        )
    }

    private func rebuildDemoScreens() {
        var x: CGFloat = 0
        var rects: [CGRect] = []
        for aspect in connectedScreenAspects {
            let w = (Self.demoScreenHeight * aspect).rounded()
            rects.append(CGRect(x: x, y: 0, width: w, height: Self.demoScreenHeight))
            x += w
        }
        demoScreens = rects
        resetDemoWindowPosition()
    }

    func resetDemoWindowPosition() {
        guard let first = demoScreens.first else { return }
        let w = (first.width * 0.56).rounded()
        let h = (first.height * 0.58).rounded()
        demoWindowFrame = CGRect(
            x: first.minX + ((first.width - w) / 2).rounded(),
            y: first.minY + ((first.height - h) / 2).rounded(),
            width: w,
            height: h
        )
        demoActiveSnap = nil
        demoPreMaximizeFrame = nil
        demoIsMaximized = false
        demoLastFeedback = nil
    }

    func applyDemoAction(_ action: PaneAction) {
        if demoScreens.isEmpty { rebuildDemoScreens() }
        guard !demoScreens.isEmpty else { return }

        let options = demoLayoutOptions()
        let placement: Placement?
        switch action {
        case .moveLeft:
            demoIsMaximized = false
            demoPreMaximizeFrame = nil
            placement = Layout.place(
                window: demoWindowFrame,
                screens: demoScreens,
                direction: .left,
                lastSnap: demoActiveSnap,
                options: options
            )
        case .moveRight:
            demoIsMaximized = false
            demoPreMaximizeFrame = nil
            placement = Layout.place(
                window: demoWindowFrame,
                screens: demoScreens,
                direction: .right,
                lastSnap: demoActiveSnap,
                options: options
            )
        case .snapTop:
            demoIsMaximized = false
            demoPreMaximizeFrame = nil
            placement = Layout.placeVertical(
                window: demoWindowFrame,
                screens: demoScreens,
                edge: .top,
                lastSnap: demoActiveSnap,
                options: options
            )
        case .snapBottom:
            demoIsMaximized = false
            demoPreMaximizeFrame = nil
            placement = Layout.placeVertical(
                window: demoWindowFrame,
                screens: demoScreens,
                edge: .bottom,
                lastSnap: demoActiveSnap,
                options: options
            )
        case .maximize:
            if let maxPlacement = Layout.maximize(
                window: demoWindowFrame,
                screens: demoScreens,
                direction: nil,
                options: options
            ) {
                if settings.maximizeRestoresPreviousFrame,
                   demoIsMaximized,
                   let previous = demoPreMaximizeFrame
                {
                    demoPreMaximizeFrame = nil
                    demoIsMaximized = false
                    placement = Placement(frame: previous, snap: nil)
                } else {
                    demoPreMaximizeFrame = demoWindowFrame
                    demoIsMaximized = true
                    placement = maxPlacement
                }
            } else {
                placement = nil
            }
        case .moveLeftMaximize:
            demoPreMaximizeFrame = nil
            placement = Layout.moveDisplay(
                window: demoWindowFrame,
                screens: demoScreens,
                direction: .left,
                lastSnap: demoActiveSnap,
                options: options
            )
            demoIsMaximized = options.maximizeOnCrossDisplay || demoIsMaximized
        case .moveRightMaximize:
            demoPreMaximizeFrame = nil
            placement = Layout.moveDisplay(
                window: demoWindowFrame,
                screens: demoScreens,
                direction: .right,
                lastSnap: demoActiveSnap,
                options: options
            )
            demoIsMaximized = options.maximizeOnCrossDisplay || demoIsMaximized
        }

        guard let placement else { return }
        demoWindowFrame = placement.frame
        demoActiveSnap = placement.snap
        demoLastFeedback = demoFeedbackText(for: action, placement: placement)
    }

    func applyDemoFractionIndex(_ index: Int) {
        if demoScreens.isEmpty { rebuildDemoScreens() }
        guard !demoScreens.isEmpty else { return }
        let fractions = settings.widthCycle.fractions
        guard fractions.indices.contains(index) else { return }

        let side = demoActiveSnap?.side ?? .left
        let screenIdx = currentDemoScreenIndex() ?? 0
        let screen = demoScreens[screenIdx]
        let snap = Snap(side: side, fractionIndex: index)
        demoIsMaximized = false
        demoPreMaximizeFrame = nil
        demoActiveSnap = snap
        demoWindowFrame = Layout.snapped(to: screen, snap, options: demoLayoutOptions())
        let sideName = side == .left ? "Left" : "Right"
        let fracLabel = Self.fractionLabel(for: fractions[index])
        demoLastFeedback = "Display \(screenIdx + 1) · \(sideName) \(fracLabel)"
    }

    private func syncDemoToSettingsChange(old: PaneShiftSettings, new: PaneShiftSettings) {
        guard !demoScreens.isEmpty else { return }
        guard old.windowGap != new.windowGap
            || old.widthCycle != new.widthCycle
            || old.applyGapToMaximize != new.applyGapToMaximize
        else { return }

        let options = demoLayoutOptions(for: new)
        let screenIdx = currentDemoScreenIndex() ?? 0
        let screen = demoScreens[screenIdx]

        if let snap = demoActiveSnap {
            let clamped = Snap(
                side: snap.side,
                fractionIndex: min(snap.fractionIndex, max(0, options.fractions.count - 1))
            )
            demoActiveSnap = clamped
            demoWindowFrame = Layout.snapped(to: screen, clamped, options: options)
        } else if demoIsMaximized {
            demoWindowFrame = Layout.maximizedFrame(for: screen, options: options)
        }
    }

    private func currentDemoScreenIndex() -> Int? {
        let centre = CGPoint(x: demoWindowFrame.midX, y: demoWindowFrame.midY)
        if let idx = demoScreens.firstIndex(where: { $0.contains(centre) }) {
            return idx
        }
        return demoScreens.indices.first
    }

    private func demoFeedbackText(for action: PaneAction, placement: Placement) -> String {
        let combo = settings.combo(for: action)?.compactLabel ?? action.title
        let centre = CGPoint(x: placement.frame.midX, y: placement.frame.midY)
        let displayNum = (demoScreens.firstIndex(where: { $0.contains(centre) }) ?? 0) + 1

        if let snap = placement.snap {
            let sideName = snap.side == .left ? "Left" : "Right"
            let fractions = settings.widthCycle.fractions
            let frac = fractions.indices.contains(snap.fractionIndex) ? fractions[snap.fractionIndex] : 0.5
            return "\(combo) · Display \(displayNum) · \(sideName) \(Self.fractionLabel(for: frac))"
        }
        if demoIsMaximized {
            return "\(combo) · Display \(displayNum) · Maximized"
        }
        if action == .maximize {
            return "\(combo) · Display \(displayNum) · Restored"
        }
        return "\(combo) · Display \(displayNum)"
    }

    private static func fractionLabel(for value: CGFloat) -> String {
        if abs(value - 0.5) < 0.02 { return "1/2" }
        if abs(value - 1.0 / 3.0) < 0.02 { return "1/3" }
        if abs(value - 2.0 / 3.0) < 0.02 { return "2/3" }
        if abs(value - 0.25) < 0.02 { return "1/4" }
        if abs(value - 0.75) < 0.02 { return "3/4" }
        return "\(Int((value * 100).rounded()))%"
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
