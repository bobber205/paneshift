import AppKit
import SwiftUI

@MainActor
final class PreferencesWindowController: NSWindowController, NSWindowDelegate {
    private let store: PreferencesStore

    init(store: PreferencesStore) {
        self.store = store
        let hostingController = NSHostingController(rootView: PreferencesView(store: store))
        let window = NSWindow(contentViewController: hostingController)
        window.title = "PaneShift Preferences"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 680, height: 530))
        window.center()
        window.setFrameAutosaveName("PaneShiftPreferencesWindow")

        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var isVisibleAndActive: Bool {
        guard let window else { return false }
        return NSApp.isActive && window.isVisible && window.isKeyWindow
    }

    func showAndActivate() {
        store.startStatusPolling()
        guard let window else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        store.refreshSystemStatus()
        store.refreshScreenLayout()
    }

    func windowDidResignKey(_ notification: Notification) {
        store.stopRecording()
    }

    func windowWillClose(_ notification: Notification) {
        store.stopRecording()
        store.stopStatusPolling()
    }
}
