import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let settings = AppSettings()
    let monitor = BatteryMonitor()
    let history = HistoryStore()
    let alerts = AlertManager()
    let energy = EnergyMonitor()
    let devices = DeviceMonitor()
    let chargeLimit = ChargeLimitController()
    let navigation = SettingsNavigation()

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var settingsWindow: NSWindow?
    private var lastIconKey = ""
    private var appearanceObservation: NSKeyValueObservation?
    private var deviceTimer: Timer?
    private var bleTimer: Timer?
    private var energyTimer: Timer?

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
            monitor: monitor, history: history, energy: energy, devices: devices,
            settings: settings, alerts: alerts, chargeLimit: chargeLimit,
            openSettings: { [weak self] page in self?.showSettings(page: page) },
            quit: { NSApp.terminate(nil) }
        ))
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        monitor.onUpdate = { [weak self] info in
            guard let self else { return }
            self.history.record(info)
            self.chargeLimit.refresh()
            self.chargeLimit.handle(info)
            self.alerts.evaluate(info)
            self.updateIcon()
        }
        devices.onUpdate = { [weak self] list in
            self?.alerts.evaluateDevices(list)
            self?.updateIcon()
        }
        settings.onChange = { [weak self] in self?.applySettings() }

        alerts.requestAuthorization()
        applySettings()
        monitor.start()
        devices.refresh()

        // Bağlı cihazların pili yavaş değişir; arka planda 2 dakikada bir yeterli.
        deviceTimer = Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.devices.refresh() }
        }
        // iPhone'un kısa bağlantılarını kaçırmamak için Bluetooth pil okumalarını sık yokla (ucuz).
        bleTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.devices.refreshBLE() }
        }

        // Geliştirme/deneme için başlatma seçenekleri
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--settings-page"), i + 1 < args.count {
            showSettings(page: SettingsPage(rawValue: args[i + 1]))
        } else if args.contains("--open-settings") {
            showSettings()
        }
        if CommandLine.arguments.contains("--test-alert") { alerts.sendTest(position: .center, notification: true, glow: true) }
        if CommandLine.arguments.contains("--open-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self, let button = self.statusItem.button else { return }
                self.openPopover(from: button)
            }
        }
        // Geliştirme: --panel-test ile bölümleri sırayla aç/kapat (tıklamayla aynı yol)
        if CommandLine.arguments.contains("--panel-test") {
            popover.behavior = .applicationDefined // test sırasında odak kaybında kapanmasın
            DispatchQueue.main.asyncAfter(deadline: .now() + 21) { [weak self] in self?.popover.performClose(nil) }
            let steps: [(Double, ReferenceWritableKeyPath<AppSettings, Bool>)] = [
                (3, \.infoExpanded), (6, \.energyExpanded), (9, \.historyExpanded),
                (12, \.infoExpanded), (15, \.energyExpanded), (18, \.historyExpanded),
            ]
            for (t, key) in steps {
                DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in
                    guard let self else { return }
                    withAnimation(.snappy(duration: 0.25)) { self.settings[keyPath: key].toggle() }
                }
            }
        }
    }

    private func applySettings() {
        alerts.criticalLevel = settings.criticalLevel
        let appearance: NSAppearance? = switch settings.panelAppearance {
        case .system: nil
        case .dark: NSAppearance(named: .darkAqua)
        case .light: NSAppearance(named: .aqua)
        }
        // Yalnızca değiştiyse ata: açık paneldeki görünümü yeniden atamak arka planı bozuyor.
        if popover.appearance?.name != appearance?.name {
            popover.appearance = appearance
        }
        updateIcon()
    }

    func updateIcon() {
        guard let button = statusItem?.button else { return }
        var options = MenuBarIconRenderer.Options(settings)
        let shown = settings.menuBarDevices(from: devices.devices)
        options.devices = shown.compactMap { d in d.level.map { .init(symbol: d.symbol, level: $0, stale: !d.isLive) } }
        var tip = "Amper — %\(monitor.info.level) · \(monitor.info.statusText)"
        for d in shown {
            tip += "\n\(d.name): %\(d.level ?? 0)"
            if let seen = d.lastSeen { tip += " (bağlı değil, \(seen.formatted(.relative(presentation: .named))))" }
        }
        button.toolTip = tip

        // Görüntü değişmediyse yeniden atama: aksi halde durum öğesi yeniden yerleşir ve
        // açık panel yerinden oynayabilir.
        let info = monitor.info
        let key = "\(options)|\(info.level)|\(info.isCharging)|\(info.isPluggedIn)|\(info.isCharged)|\(info.lowPowerMode)|\(info.hasBattery)|\(options.showTime ? "\(info.timeToFull ?? -1)/\(info.timeToEmpty ?? -1)" : "")|\(button.effectiveAppearance.name.rawValue)"
        guard key != lastIconKey else { return }
        lastIconKey = key
        button.image = MenuBarIconRenderer.image(info: info, options: options)
        button.imagePosition = .imageOnly
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            openPopover(from: sender)
        }
    }

    private func openPopover(from button: NSStatusBarButton) {
        monitor.refresh()
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    // MARK: NSPopoverDelegate

    func popoverWillShow(_ notification: Notification) {
        chargeLimit.refresh()
        if settings.devicesExpanded { devices.refresh() }
        if settings.energyExpanded { energy.refresh() }
        energyTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.settings.energyExpanded else { return }
                self.energy.refresh()
            }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        energyTimer?.invalidate()
        energyTimer = nil
    }

    // MARK: Menü ve ayarlar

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

    func showSettings(page: SettingsPage? = nil) {
        popover.performClose(nil)
        if let page { navigation.page = page }
        if settingsWindow == nil {
            let models = SettingsModels(settings: settings, alerts: alerts, monitor: monitor, history: history,
                                        energy: energy, devices: devices, chargeLimit: chargeLimit)
            let hosting = NSHostingController(rootView: SettingsView(models: models, navigation: navigation))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Amper Ayarları"
            window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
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
