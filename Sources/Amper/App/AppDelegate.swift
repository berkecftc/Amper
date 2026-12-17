import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let monitor = BatteryMonitor()
    let history = HistoryStore()
    let alerts = AlertManager()

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var settingsWindow: NSWindow?
    private var appearanceObservation: NSKeyValueObservation?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "AmperStatusItem"
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            // Menü çubuğu açık/koyu değişince ikonu yeniden çiz.
            appearanceObservation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.updateIcon() }
            }
        }

        let hosting = NSHostingController(rootView: PopoverView(
            monitor: monitor,
            history: history,
            openSettings: { [weak self] in self?.showSettings() },
            quit: { NSApp.terminate(nil) }
        ))
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        popover.behavior = .transient
        popover.animates = true

        monitor.onUpdate = { [weak self] info in
            guard let self else { return }
            self.history.record(info)
            self.alerts.evaluate(info)
            self.updateIcon()
        }
        settings.onChange = { [weak self] in self?.updateIcon() }

        alerts.requestAuthorization()
        monitor.start()
    }

    func updateIcon() {
        guard let button = statusItem?.button else { return }
        button.image = MenuBarIconRenderer.image(info: monitor.info, options: .init(settings))
        button.imagePosition = .imageOnly
        button.toolTip = "Amper — %\(monitor.info.level) · \(monitor.info.statusText)"
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            monitor.refresh()
            NSApp.activate()
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Ayarlar…", action: #selector(showSettingsAction), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Amper'den Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func showSettingsAction() { showSettings() }

    func showSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView(
                settings: settings, alerts: alerts, monitor: monitor, history: history
            ))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Amper Ayarları"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

extension MenuBarIconRenderer.Options {
    @MainActor init(_ s: AppSettings) { self = MenuBarIconRenderer.options(from: s) }
}
