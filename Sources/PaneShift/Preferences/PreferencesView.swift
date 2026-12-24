import AppKit
import SwiftUI
import WindowGeometry

enum BuildInfo {
    static var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
    }

    static var build: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
    }

    static var gitSHA: String {
        (Bundle.main.object(forInfoDictionaryKey: "PaneShiftGitSHA") as? String) ?? "dev"
    }

    static var buildDate: String {
        (Bundle.main.object(forInfoDictionaryKey: "PaneShiftBuildDate") as? String) ?? ""
    }

    static var displayString: String {
        buildDate.isEmpty
            ? "v\(version) (\(build)) · \(gitSHA)"
            : "v\(version) (\(build)) · \(gitSHA) · \(buildDate)"
    }
}

enum PreferencesTab: String, CaseIterable, Identifiable {
    case shortcuts
    case behavior
    case general

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shortcuts: return "Shortcuts"
        case .behavior: return "Behavior"
        case .general: return "General"
        }
    }

    var symbolName: String {
        switch self {
        case .shortcuts: return "keyboard"
        case .behavior: return "gearshape"
        case .general: return "slider.horizontal.3"
        }
    }
}

struct PreferencesView: View {
    @ObservedObject var store: PreferencesStore
    @State private var selectedTab: PreferencesTab = .shortcuts
    @State private var hoveredAction: PaneAction?

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()

            Group {
                switch selectedTab {
                case .shortcuts:
                    ShortcutsTabView(store: store, hoveredAction: $hoveredAction)
                case .behavior:
                    BehaviorTabView(store: store)
                case .general:
                    GeneralTabView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            bottomStatusStrip
        }
        .frame(width: 680, height: 530)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            store.refreshSystemStatus()
        }
    }

    // MARK: - Top Centered Icon Tabs (Native Sequoia Style)

    private var tabBar: some View {
        HStack(spacing: 8) {
            ForEach(PreferencesTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    if tab != .shortcuts {
                        store.stopRecording()
                    }
                    selectedTab = tab
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 16, weight: .medium))
                        Text(tab.title)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    }
                    .foregroundColor(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 72, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }

    // MARK: - Persistent Bottom Status Strip

    private var bottomStatusStrip: some View {
        HStack(spacing: 14) {
            Button {
                if !store.bridgeStatus.isReady {
                    store.performPrimaryBridgeAction()
                } else {
                    selectedTab = .general
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 8, height: 8)
                    Text(statusLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Text("Launch at Login")
                    .font(.system(size: 12))
                    .foregroundColor(.primary)
                Toggle("", isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            HStack(spacing: 6) {
                Text("Window Gap: \(store.settings.windowGap) px")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundColor(.primary)
                    .frame(width: 110, alignment: .trailing)
                Slider(
                    value: Binding(
                        get: { Double(store.settings.windowGap) },
                        set: { store.settings.windowGap = Int($0.rounded()) }
                    ),
                    in: Double(PaneShiftSettings.minWindowGap)...Double(PaneShiftSettings.maxWindowGap),
                    step: 2
                )
                .frame(width: 86)
                .controlSize(.small)
            }

            Button("Reset Defaults") {
                store.resetDefaults()
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }

    private var statusDotColor: Color {
        switch store.bridgeStatus {
        case .ready: return Color(nsColor: .systemGreen)
        case .needsShortcutInstall, .needsAutomationPermission: return Color(nsColor: .systemOrange)
        case .unavailable: return Color(nsColor: .systemRed)
        }
    }

    private var statusLabel: String {
        switch store.bridgeStatus {
        case .ready: return "Shortcuts Ready"
        case .needsAutomationPermission(let denied):
            return denied ? "Automation Denied" : "Allow Automation…"
        case .needsShortcutInstall: return "Install Shortcut…"
        case .unavailable: return "Setup Required"
        }
    }
}

// MARK: - Shortcuts Tab

private struct ShortcutsTabView: View {
    @ObservedObject var store: PreferencesStore
    @Binding var hoveredAction: PaneAction?

    var body: some View {
        VStack(spacing: 14) {
            DualMonitorHeroBanner(
                windowGap: store.settings.windowGap,
                hoveredAction: hoveredAction
            )

            InsetGroupCard {
                ForEach(Array(PaneAction.allCases.enumerated()), id: \.element.id) { index, action in
                    ShortcutRow(
                        action: action,
                        combo: store.settings.combo(for: action),
                        isRecording: store.recordingAction == action,
                        errorMessage: store.inlineError(for: action),
                        isHovered: hoveredAction == action,
                        onToggleRecord: {
                            store.toggleRecording(for: action)
                        },
                        onClear: {
                            store.stopRecording()
                            _ = store.setShortcut(nil, for: action)
                        }
                    )
                    .onHover { inside in
                        hoveredAction = inside ? action : (hoveredAction == action ? nil : hoveredAction)
                    }

                    if index < PaneAction.allCases.count - 1 {
                        Divider()
                            .padding(.leading, 14)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .onDisappear {
            store.stopRecording()
        }
    }
}

private struct ShortcutRow: View {
    let action: PaneAction
    let combo: KeyCombo?
    let isRecording: Bool
    let errorMessage: String?
    let isHovered: Bool
    let onToggleRecord: () -> Void
    let onClear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(action.title)
                    .font(.system(size: 13))
                    .foregroundColor(.primary)

                Spacer()

                if isRecording {
                    HStack(spacing: 6) {
                        Text("Press keys…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color.accentColor)
                        Text("Esc")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                            )
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.accentColor.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.accentColor, lineWidth: 1.5)
                    )
                    .onTapGesture {
                        onToggleRecord()
                    }
                } else {
                    HStack(spacing: 6) {
                        Button(action: onToggleRecord) {
                            if let combo {
                                HStack(spacing: 5) {
                                    ForEach(Array(combo.tokens.enumerated()), id: \.offset) { _, token in
                                        KeycapView(label: token)
                                    }
                                }
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(isHovered ? Color.accentColor.opacity(0.08) : Color.clear)
                                )
                            } else {
                                Text("Click to set")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .fill(Color(nsColor: .controlBackgroundColor))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .stroke(Color(nsColor: .separatorColor), lineWidth: 0.75)
                                    )
                            }
                        }
                        .buttonStyle(.plain)
                        .help("Click to record a new shortcut (Delete to clear)")

                        if combo != nil && isHovered {
                            Button(action: onClear) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Clear shortcut")
                        }
                    }
                }
            }

            if let errorMessage {
                HStack(spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                    Text(errorMessage)
                        .font(.system(size: 11))
                }
                .foregroundColor(Color(nsColor: .systemOrange))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(isRecording ? Color.accentColor.opacity(0.05) : (isHovered ? Color.accentColor.opacity(0.04) : Color.clear))
    }
}

private struct KeycapView: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(.primary)
            .frame(minWidth: 24, minHeight: 22)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: Color.black.opacity(0.08), radius: 0.5, x: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 0.75)
            )
    }
}

private struct DualMonitorHeroBanner: View {
    let windowGap: Int
    let hoveredAction: PaneAction?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor).opacity(0.7), lineWidth: 0.75)
                )

            VStack(spacing: 6) {
                // Fraction badges above left display
                HStack(spacing: 24) {
                    Spacer().frame(width: 58)
                    fractionPill("1/3")
                    fractionPill("2/3")
                    Spacer()
                }
                .padding(.top, 10)

                HStack(spacing: 12) {
                    monitorIllustration(showGuides: true, fillRightSplit: false)
                    monitorIllustration(showGuides: false, fillRightSplit: true)
                }
                .overlay {
                    // Gliding cobalt window bridging the two displays
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.25, green: 0.56, blue: 0.99), Color(red: 0.14, green: 0.42, blue: 0.93)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 96, height: 60)
                            .overlay(alignment: .topLeading) {
                                HStack(spacing: 3) {
                                    Circle().fill(Color.white.opacity(0.75)).frame(width: 4, height: 4)
                                    Circle().fill(Color.white.opacity(0.55)).frame(width: 4, height: 4)
                                    Circle().fill(Color.white.opacity(0.55)).frame(width: 4, height: 4)
                                }
                                .padding(6)
                            }
                            .shadow(color: Color.accentColor.opacity(0.28), radius: 8, x: 0, y: 4)

                        VStack(alignment: .leading, spacing: 5) {
                            Capsule().fill(Color.accentColor.opacity(0.45)).frame(width: 34, height: 2)
                            Capsule().fill(Color.accentColor.opacity(0.32)).frame(width: 24, height: 2)
                            Capsule().fill(Color.accentColor.opacity(0.38)).frame(width: 38, height: 2)
                            Capsule().fill(Color.accentColor.opacity(0.24)).frame(width: 18, height: 2)
                        }
                    }
                    .offset(x: glideOffset, y: -6)
                    .animation(.easeInOut(duration: 0.2), value: hoveredAction)
                }
                .padding(.bottom, 12)
            }
        }
        .frame(height: 186)
    }

    private var glideOffset: CGFloat {
        switch hoveredAction {
        case .moveLeft, .moveLeftMaximize: return -34
        case .moveRight, .moveRightMaximize: return 34
        case .maximize: return 0
        case nil: return -6
        }
    }

    private func fractionPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(Color.accentColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.accentColor.opacity(0.14)))
    }

    private func monitorIllustration(showGuides: Bool, fillRightSplit: Bool) -> some View {
        let inset = CGFloat(max(4, min(10, 4 + windowGap / 3)))
        return VStack(spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color(nsColor: .labelColor).opacity(0.85), lineWidth: 3)
                    )

                if showGuides {
                    HStack(spacing: inset / 2) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.accentColor.opacity(0.08))
                            .overlay(fractionPill("1/2"))
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.accentColor.opacity(0.05))
                    }
                    .padding(inset + 2)
                } else if fillRightSplit {
                    HStack(spacing: inset / 2) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.accentColor.opacity(0.08))
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.accentColor.opacity(0.06))
                            .frame(width: 48)
                    }
                    .padding(inset + 2)
                }
            }
            .frame(width: 176, height: 108)

            // Minimal monitor stand
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(width: 28, height: 14)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(nsColor: .separatorColor).opacity(0.85))
                .frame(width: 58, height: 4)
        }
    }
}

// MARK: - Behavior Tab

private struct BehaviorTabView: View {
    @ObservedObject var store: PreferencesStore

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                InsetGroupCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Edge Snap Width Cycle")
                                .font(.system(size: 13))
                            Text("Width sequence when pressing Move Left/Right at a screen edge")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Picker("", selection: $store.settings.widthCycle) {
                            ForEach(WidthCyclePreset.allCases) { preset in
                                Text(preset.title).tag(preset)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 150)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    Divider().padding(.leading, 14)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Multi-Monitor Crossing")
                                .font(.system(size: 13))
                            Text("Choose whether arrows cross displays immediately or snap at the edge first")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Picker("", selection: $store.settings.crossingMode) {
                            ForEach(MultiMonitorCrossingMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 220)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    Divider().padding(.leading, 14)

                    behaviorToggleRow(
                        title: "Preserve snap width across displays",
                        subtitle: "Keep a snapped window's half or third fraction when moving to another monitor",
                        isOn: $store.settings.preserveSnapAcrossDisplays
                    )
                }

                InsetGroupCard {
                    behaviorToggleRow(
                        title: "Apply Window Gap to Maximize",
                        subtitle: "Leave the configured outer gap when maximizing windows",
                        isOn: $store.settings.applyGapToMaximize
                    )

                    Divider().padding(.leading, 14)

                    behaviorToggleRow(
                        title: "Restore window on second Maximize press",
                        subtitle: "Pressing Maximize on an already maximized window returns it to its prior frame",
                        isOn: $store.settings.maximizeRestoresPreviousFrame
                    )

                    Divider().padding(.leading, 14)

                    behaviorToggleRow(
                        title: "Play alert sound when a move is unavailable",
                        subtitle: "Beep when targeting full-screen windows or when no focused window is found",
                        isOn: $store.settings.playBeepOnUnavailableMove
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }

    private func behaviorToggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - General Tab (Mac App Store Clean — Zero Custom Updater)

private struct GeneralTabView: View {
    @ObservedObject var store: PreferencesStore
    @State private var copiedBuildInfo = false

    var body: some View {
        VStack(spacing: 14) {
            InsetGroupCard {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("PaneShift")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Native macOS Multi-Monitor Window Mover")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        Text(BuildInfo.displayString)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }
                    Spacer()
                    Button(copiedBuildInfo ? "Copied" : "Copy Build Info") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(BuildInfo.displayString, forType: .string)
                        copiedBuildInfo = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copiedBuildInfo = false
                        }
                    }
                    .controlSize(.small)
                }
                .padding(14)
            }

            InsetGroupCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mac App Store Sandboxed Window Bridge")
                            .font(.system(size: 13, weight: .medium))
                        Text(bridgeDescription)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    if store.bridgeStatus.isReady {
                        Label("Ready", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(nsColor: .systemGreen))
                    } else {
                        Button(bridgeActionTitle) {
                            store.performPrimaryBridgeAction()
                        }
                        .controlSize(.small)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider().padding(.leading, 14)

                HStack {
                    Text("Helper Shortcut")
                        .font(.system(size: 13))
                    Spacer()
                    Button("Reinstall 'PaneShift Move'…") {
                        store.installHelperShortcut()
                    }
                    .controlSize(.small)
                    Button("Automation Settings…") {
                        store.openAutomationSettings()
                    }
                    .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            InsetGroupCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch at Login")
                            .font(.system(size: 13))
                        if let error = store.launchAtLoginError {
                            Text(error)
                                .font(.system(size: 11))
                                .foregroundColor(Color(nsColor: .systemRed))
                        }
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.launchAtLogin },
                        set: { store.setLaunchAtLogin($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider().padding(.leading, 14)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show Menu Bar Icon")
                            .font(.system(size: 13))
                        Text("Re-open PaneShift from Applications or Spotlight anytime to open Preferences")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $store.settings.showMenuBarIcon)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var bridgeDescription: String {
        switch store.bridgeStatus {
        case .ready:
            return "Shortcuts Events automation and 'PaneShift Move' helper shortcut are active."
        case .needsAutomationPermission(let denied):
            return denied
                ? "Automation permission was denied. Enable Shortcuts Events in System Settings → Privacy & Security → Automation."
                : "Allow PaneShift to trigger the bundled 'PaneShift Move' helper via Shortcuts Events."
        case .needsShortcutInstall:
            return "Install the bundled one-click 'PaneShift Move' shortcut to move windows inside the App Sandbox."
        case .unavailable(let reason):
            return reason
        }
    }

    private var bridgeActionTitle: String {
        switch store.bridgeStatus {
        case .ready: return "Refresh"
        case .needsAutomationPermission(let denied):
            return denied ? "Open Settings…" : "Allow Automation…"
        case .needsShortcutInstall: return "Install Shortcut…"
        case .unavailable: return "Open Settings…"
        }
    }
}

// MARK: - Shared Card Container

private struct InsetGroupCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.75))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color(nsColor: .separatorColor).opacity(0.7), lineWidth: 0.75)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
