// HUD snapshot. test.sh appends this to a main.swift without its startup:
//   ./test.sh snapshot <main.swift> <out.png> <level dB> [muted]
// Shows the panel at that level over white and saves the panel's window,
// margins included, as a PNG. Uses only VolumeHUD(), show(_:device:) and
// MonitorState(raw:muted:), which older main.swift files have too.

let snapshotArguments = CommandLine.arguments
guard snapshotArguments.count >= 3, let snapshotLevel = Double(snapshotArguments[2]) else {
    print("usage: test.sh snapshot <main.swift> <out.png> <level dB> [muted]")
    exit(2)
}
let snapshotPath = snapshotArguments[1]
let snapshotMuted = snapshotArguments.count > 3 && snapshotArguments[3] == "muted"

let snapshotApp = NSApplication.shared
snapshotApp.setActivationPolicy(.accessory)

// White under the top of every screen, where the panel can hang, below the
// panel's own level.
let snapshotBackgrounds: [NSWindow] = NSScreen.screens.map { screen in
    let top = screen.frame
    let window = NSWindow(contentRect: NSRect(x: top.minX, y: top.maxY - 300, width: top.width, height: 300),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.backgroundColor = .white
    window.level = .floating
    window.ignoresMouseEvents = true
    window.orderFrontRegardless()
    return window
}

let snapshotHUD = VolumeHUD()
DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
    snapshotHUD.show(MonitorState(raw: Int16(snapshotLevel * 256), muted: snapshotMuted), device: "Audient iD14")
}
DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
    let pid = ProcessInfo.processInfo.processIdentifier
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    let statusBar = Int(CGWindowLevelForKey(.statusWindow))
    guard let panel = windows.first(where: {
              ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == statusBar
          }),
          let bounds = panel[kCGWindowBounds as String] as? [String: CGFloat],
          let x = bounds["X"], let y = bounds["Y"], let w = bounds["Width"], let h = bounds["Height"] else {
        print("snapshot: the panel's window is not on screen")
        exit(1)
    }
    let capture = Process()
    capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    capture.arguments = ["-x", "-R", "\(Int(x)),\(Int(y)),\(Int(w)),\(Int(h))", snapshotPath]
    do { try capture.run() } catch { print("snapshot: \(error)"); exit(1) }
    capture.waitUntilExit()
    print("snapshot: \(snapshotPath) (\(Int(w)) x \(Int(h)) at \(Int(x)), \(Int(y)))")
    exit(capture.terminationStatus)
}
snapshotApp.run()
