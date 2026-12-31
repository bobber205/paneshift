import AppKit
import Carbon
import Foundation
import os
import WindowGeometry

private let bridgeLog = Logger(subsystem: "local.alexwait.PaneShift", category: "shortcuts-bridge")

/// Readiness state of the Mac App Store–sandboxed Shortcuts bridge.
enum BridgeStatus: Equatable, Sendable {
    case ready
    case needsAutomationPermission(denied: Bool)
    case needsShortcutInstall
    case unavailable(String)

    var isReady: Bool { self == .ready }
}

enum BridgeError: Error, LocalizedError {
    case automationDenied
    case shortcutNotInstalled
    case encodingFailed
    case executionFailed(String)

    var errorDescription: String? {
        switch self {
        case .automationDenied:
            return "Automation permission for Shortcuts Events is not granted."
        case .shortcutNotInstalled:
            return "The '\(ShortcutsBridge.shortcutName)' helper shortcut is not installed yet."
        case .encodingFailed:
            return "Could not encode window coordinates."
        case .executionFailed(let message):
            return message
        }
    }
}

/// Abstraction over how window moves are executed, keeping `WindowMover` testable and decoupled.
protocol WindowMovingBackend: AnyObject {
    func status(promptIfNeeded: Bool) -> BridgeStatus
    func move(appName: String, to frame: CGRect, sourceFrame: CGRect?) -> Result<TimeInterval, BridgeError>
    func installHelperShortcut() -> Bool
    func openAutomationSettings()
}

extension WindowMovingBackend {
    func move(appName: String, to frame: CGRect) -> Result<TimeInterval, BridgeError> {
        move(appName: appName, to: frame, sourceFrame: nil)
    }
}

/// 100% App Sandbox–compliant window-moving backend using `com.apple.security.scripting-targets`
/// (`com.apple.shortcuts.events` -> `com.apple.shortcuts.run`) to drive macOS's built-in
/// Shortcuts window actions in the background without opening the Shortcuts app.
final class ShortcutsBridge: WindowMovingBackend {
    static let shortcutName = "PaneShift Move"
    static let shortcutsEventsBundleID = "com.apple.shortcuts.events"
    static let shortcutsEventsURL = URL(fileURLWithPath: "/System/Library/CoreServices/Shortcuts Events.app")

    private let queue = DispatchQueue(label: "local.alexwait.PaneShift.shortcuts-bridge", qos: .userInteractive)
    private var compiledRunScript: NSAppleScript?
    private var compiledExistsScript: NSAppleScript?

    init() {
        // Pre-compile AppleScript handlers off the main thread so the first hotkey press skips compile latency.
        queue.async { [weak self] in
            _ = self?.loadRunScript()
            _ = self?.loadExistsScript()
        }
    }

    func status(promptIfNeeded: Bool) -> BridgeStatus {
        ensureShortcutsEventsRunning()

        let perm = determineAutomationPermission(askUserIfNeeded: false)
        switch perm {
        case noErr:
            break
        case OSStatus(errAEEventWouldRequireUserConsent):
            if promptIfNeeded {
                // Sending a scoped `com.apple.shortcuts.run` event reliably triggers macOS's
                // Automation consent sheet (unlike wildcard AEDeterminePermissionToAutomateTarget).
                let exists = shortcutExists()
                let updatedPerm = determineAutomationPermission(askUserIfNeeded: false)
                if updatedPerm == noErr {
                    return exists ? .ready : .needsShortcutInstall
                }
                return .needsAutomationPermission(denied: updatedPerm == OSStatus(errAEEventNotPermitted))
            }
            return .needsAutomationPermission(denied: false)
        case OSStatus(errAEEventNotPermitted):
            return .needsAutomationPermission(denied: true)
        case OSStatus(procNotFound):
            return .needsAutomationPermission(denied: false)
        default:
            return .unavailable("Automation check returned OSStatus \(perm)")
        }

        if shortcutExists() {
            return .ready
        }
        return .needsShortcutInstall
    }

    func move(appName: String, to frame: CGRect, sourceFrame: CGRect? = nil) -> Result<TimeInterval, BridgeError> {
        let payload = ShortcutMovePayload(app: appName, frame: frame, sourceFrame: sourceFrame)
        let json: String
        do {
            json = try payload.jsonString()
        } catch {
            return .failure(.encodingFailed)
        }

        return queue.sync {
            let start = CFAbsoluteTimeGetCurrent()
            ensureShortcutsEventsRunning()

            guard let script = loadRunScript() else {
                return .failure(.executionFailed("Failed to compile Shortcuts runner script"))
            }

            var errorDict: NSDictionary?
            let event = makeSubroutineEvent(
                handlerName: "run_paneshift_move",
                arguments: [Self.shortcutName, json]
            )
            _ = script.executeAppleEvent(event, error: &errorDict)
            let elapsed = CFAbsoluteTimeGetCurrent() - start

            if let errorDict {
                let code = (errorDict[NSAppleScript.errorNumber] as? Int) ?? 0
                let message = (errorDict[NSAppleScript.errorMessage] as? String) ?? "Unknown Shortcuts error"
                bridgeLog.error("Shortcuts run failed (\(code, privacy: .public)): \(message, privacy: .public) in \(Int(elapsed * 1000), privacy: .public)ms")
                if code == Int(errAEEventNotPermitted) || code == Int(errAEEventWouldRequireUserConsent) {
                    return .failure(.automationDenied)
                }
                if code == -1728 || message.localizedCaseInsensitiveContains("Can’t get shortcut") || message.localizedCaseInsensitiveContains("Can't get shortcut") {
                    return .failure(.shortcutNotInstalled)
                }
                return .failure(.executionFailed(message))
            }

            bridgeLog.info("Moved \(appName, privacy: .public) -> (\(payload.x),\(payload.y) \(payload.w)x\(payload.h)) via Shortcuts in \(Int(elapsed * 1000), privacy: .public)ms")
            return .success(elapsed)
        }
    }

    @discardableResult
    func installHelperShortcut() -> Bool {
        guard let url = bundledShortcutURL() else {
            bridgeLog.error("Bundled '\(Self.shortcutName).shortcut' not found in Resources")
            return false
        }
        return NSWorkspace.shared.open(url)
    }

    func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    func bundledShortcutURL() -> URL? {
        if let url = Bundle.main.url(forResource: Self.shortcutName, withExtension: "shortcut") {
            return url
        }
        // Fallback for `swift run` from repository root during development
        let devURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/\(Self.shortcutName).shortcut")
        return FileManager.default.fileExists(atPath: devURL.path) ? devURL : nil
    }

    // MARK: - Private helpers

    private func ensureShortcutsEventsRunning() {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: Self.shortcutsEventsBundleID).isEmpty
        guard !running, FileManager.default.fileExists(atPath: Self.shortcutsEventsURL.path) else { return }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.hides = true
        config.addsToRecentItems = false

        let semaphore = DispatchSemaphore(value: 0)
        NSWorkspace.shared.openApplication(at: Self.shortcutsEventsURL, configuration: config) { _, _ in
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 1.5)
    }

    private func determineAutomationPermission(askUserIfNeeded: Bool) -> OSStatus {
        guard let bundleData = Self.shortcutsEventsBundleID.data(using: .utf8) else {
            return OSStatus(paramErr)
        }
        var targetDesc = AEDesc()
        let createStatus = bundleData.withUnsafeBytes { raw in
            AECreateDesc(typeApplicationBundleID, raw.baseAddress, raw.count, &targetDesc)
        }
        guard createStatus == noErr else { return OSStatus(createStatus) }
        defer { AEDisposeDesc(&targetDesc) }

        return AEDeterminePermissionToAutomateTarget(
            &targetDesc,
            typeWildCard,
            typeWildCard,
            askUserIfNeeded
        )
    }

    private func shortcutExists() -> Bool {
        queue.sync {
            guard let script = loadExistsScript() else { return false }
            var errorDict: NSDictionary?
            let event = makeSubroutineEvent(
                handlerName: "has_paneshift_shortcut",
                arguments: [Self.shortcutName]
            )
            let result = script.executeAppleEvent(event, error: &errorDict)
            if errorDict != nil { return false }
            return result.booleanValue
        }
    }

    private func loadRunScript() -> NSAppleScript? {
        if let compiledRunScript { return compiledRunScript }
        let source = """
        on run_paneshift_move(shortcutName, payloadJSON)
            tell application id "com.apple.shortcuts.events"
                run shortcut shortcutName with input payloadJSON
            end tell
        end run_paneshift_move
        """
        guard let script = NSAppleScript(source: source) else { return nil }
        var errorDict: NSDictionary?
        guard script.compileAndReturnError(&errorDict) else {
            bridgeLog.error("Failed to compile run script: \(String(describing: errorDict), privacy: .public)")
            return nil
        }
        compiledRunScript = script
        return script
    }

    private func loadExistsScript() -> NSAppleScript? {
        if let compiledExistsScript { return compiledExistsScript }
        let source = """
        on has_paneshift_shortcut(shortcutName)
            tell application id "com.apple.shortcuts.events"
                return exists shortcut shortcutName
            end tell
        end has_paneshift_shortcut
        """
        guard let script = NSAppleScript(source: source) else { return nil }
        var errorDict: NSDictionary?
        guard script.compileAndReturnError(&errorDict) else { return nil }
        compiledExistsScript = script
        return script
    }

    private func makeSubroutineEvent(handlerName: String, arguments: [String]) -> NSAppleEventDescriptor {
        let target = NSAppleEventDescriptor.currentProcess()
        let event = NSAppleEventDescriptor.appleEvent(
            withEventClass: AEEventClass(kASAppleScriptSuite),
            eventID: AEEventID(kASSubroutineEvent),
            targetDescriptor: target,
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        event.setParam(
            NSAppleEventDescriptor(string: handlerName),
            forKeyword: AEKeyword(keyASSubroutineName)
        )
        let list = NSAppleEventDescriptor.list()
        for (idx, arg) in arguments.enumerated() {
            list.insert(NSAppleEventDescriptor(string: arg), at: idx + 1)
        }
        event.setParam(list, forKeyword: AEKeyword(keyDirectObject))
        return event
    }
}
