import AppKit
import WindowGeometry

let arguments = CommandLine.arguments

if let flag = arguments.firstIndex(of: "--render-icon"), arguments.indices.contains(flag + 1) {
    do {
        try StatusIcon.writePreview(to: URL(fileURLWithPath: arguments[flag + 1]))
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("Could not write icon preview: \(error)\n".utf8))
        exit(1)
    }
}

if arguments.contains("--check-sandbox-bridge") {
    let bridge = ShortcutsBridge()
    let status = bridge.status(promptIfNeeded: false)
    let screens = WindowInspector.screenMetrics()
    print("Sandbox bridge status: \(status)")
    print("Bundled shortcut: \(bridge.bundledShortcutURL()?.path ?? "missing")")
    print("Screens (\(screens.count)):")
    for (i, s) in screens.enumerated() {
        print("  [\(i)] full=\(s.fullFrame) visible=\(s.visibleFrame)")
    }
    if let front = WindowInspector.frontmostWindow() {
        print("Frontmost window: app=\(front.ownerName) pid=\(front.pid) frame=\(front.frame) fullScreen=\(front.isFullScreen)")
    } else {
        print("Frontmost window: nil")
    }
    exit(0)
}

if let flag = arguments.firstIndex(of: "--benchmark-move"), arguments.indices.contains(flag + 1) {
    let appName = arguments[flag + 1]
    let bridge = ShortcutsBridge()
    let screens = WindowInspector.visibleScreenFrames()
    guard !screens.isEmpty else {
        print("No screens detected")
        exit(1)
    }
    let targets: [(String, CGRect)] = screens.enumerated().flatMap { idx, s -> [(String, CGRect)] in
        let leftHalf = Layout.snapped(to: s, Snap(side: .left, fractionIndex: 0))
        let rightThird = Layout.snapped(to: s, Snap(side: .right, fractionIndex: 1))
        return [
            ("display[\(idx)] left 1/2", leftHalf),
            ("display[\(idx)] right 1/3", rightThird),
        ]
    }
    print("Benchmarking '\(appName)' across \(screens.count) display(s)...")
    for (label, target) in targets {
        switch bridge.move(appName: appName, to: target) {
        case .success(let elapsed):
            print("  \(label): \(Int(elapsed * 1000)) ms -> \(target)")
        case .failure(let error):
            print("  \(label): FAILED (\(error.localizedDescription))")
            exit(1)
        }
    }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
