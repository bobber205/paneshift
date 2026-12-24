import AppKit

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

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
