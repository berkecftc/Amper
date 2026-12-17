import AppKit

MainActor.assumeIsolated {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--snapshot") {
        _ = NSApplication.shared
        Snapshot.run(outputDir: i + 1 < args.count ? args[i + 1] : "snapshots")
        exit(0)
    }

    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory) // Dock'ta görünme, yalnızca menü çubuğu
    withExtendedLifetime(delegate) { app.run() }
}
