import Carbon.HIToolbox
import WindowGeometry

final class HotKeys {
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?
    private let signature: OSType = 0x504E_5348 // "PNSH"

    deinit {
        unregisterAll()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
    }

    @discardableResult
    func register(keyCode: Int, modifiers: Int, handler: @escaping () -> Void) -> Bool {
        installEventHandlerIfNeeded()
        let id = UInt32(handlers.count + 1)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(keyCode),
            UInt32(modifiers),
            EventHotKeyID(signature: signature, id: id),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else { return false }
        refs.append(ref)
        handlers[id] = handler
        return true
    }

    func unregisterAll() {
        for ref in refs {
            UnregisterEventHotKey(ref)
        }
        refs.removeAll()
        handlers.removeAll()
    }

    /// Replaces all active global hotkeys with the bindings in `settings`.
    /// Returns per-action error messages for any duplicate or OS-rejected registrations.
    @discardableResult
    func reregister(
        settings: PaneShiftSettings,
        handler: @escaping (PaneAction) -> Void
    ) -> [PaneAction: String] {
        unregisterAll()
        var errors: [PaneAction: String] = [:]
        var seenCombos: [KeyCombo: PaneAction] = [:]

        for action in PaneAction.allCases {
            guard let combo = settings.combo(for: action) else { continue }
            if let existing = seenCombos[combo] {
                errors[action] = "Conflicts with \(existing.title)"
                continue
            }
            seenCombos[combo] = action

            let registered = register(keyCode: combo.keyCode, modifiers: combo.modifiers) {
                handler(action)
            }
            if !registered {
                errors[action] = "Could not register \(combo.compactLabel) (in use by macOS or another app)"
            }
        }
        return errors
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &id
                )
                guard status == noErr else { return status }
                let hotKeys = Unmanaged<HotKeys>.fromOpaque(userData).takeUnretainedValue()
                hotKeys.handlers[id.id]?()
                return noErr
            },
            1,
            &spec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
    }
}
