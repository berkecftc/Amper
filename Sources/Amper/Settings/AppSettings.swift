import AppKit
import ServiceManagement

enum IconStyle: String, CaseIterable, Identifiable {
    case pill, percentInside, percentBeside, batteryOnly, percentOnly
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pill: "Renkli dolu pil"
        case .percentInside: "Yüzde pilin içinde"
        case .percentBeside: "Pil + yüzde"
        case .batteryOnly: "Yalnızca pil"
        case .percentOnly: "Yalnızca yüzde"
        }
    }
}

enum ColorMode: String, CaseIterable, Identifiable {
    case smart, colorful, monochrome
    var id: String { rawValue }
    var title: String {
        switch self {
        case .smart: "Akıllı (yalnızca düşük/şarjda renkli)"
        case .colorful: "Her zaman renkli"
        case .monochrome: "Tek renk"
        }
    }
}

/// Menü çubuğu ikonunun vurgu rengi (şarjda ve "her zaman renkli" modunda).
enum MenuBarTint: String, CaseIterable, Identifiable {
    case green, mint, teal, blue, purple, pink, orange, yellow
    var id: String { rawValue }
    var color: NSColor {
        switch self {
        case .green: .systemGreen
        case .mint: .systemMint
        case .teal: .systemTeal
        case .blue: .systemBlue
        case .purple: .systemPurple
        case .pink: .systemPink
        case .orange: .systemOrange
        case .yellow: .systemYellow
        }
    }
    var title: String {
        switch self {
        case .green: "Yeşil"
        case .mint: "Nane"
        case .teal: "Turkuaz"
        case .blue: "Mavi"
        case .purple: "Mor"
        case .pink: "Pembe"
        case .orange: "Turuncu"
        case .yellow: "Sarı"
        }
    }
}

/// Yüzdenin yazılış biçimi.
enum PercentFormat: String, CaseIterable, Identifiable {
    case trailing, leading, number
    var id: String { rawValue }
    func format(_ value: Int) -> String {
        switch self {
        case .trailing: "\(value)%"
        case .leading: "%\(value)"
        case .number: "\(value)"
        }
    }
    var title: String { format(79) }
}

/// Panelin vurgu rengi.
enum PanelAccent: String, CaseIterable, Identifiable {
    case automatic, green, mint, blue, purple, pink, orange
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Seviyeye göre"
        case .green: "Yeşil"
        case .mint: "Nane"
        case .blue: "Mavi"
        case .purple: "Mor"
        case .pink: "Pembe"
        case .orange: "Turuncu"
        }
    }
}

enum PanelAppearance: String, CaseIterable, Identifiable {
    case system, dark, light
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Sistem"
        case .dark: "Koyu"
        case .light: "Açık"
        }
    }
}

/// Kullanıcı tercihleri; UserDefaults'ta saklanır.
@MainActor
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored var onChange: (() -> Void)?

    // Menü çubuğu
    var iconStyle: IconStyle { didSet { save("iconStyle", iconStyle.rawValue) } }
    var colorMode: ColorMode { didSet { save("colorMode", colorMode.rawValue) } }
    var showChargingBolt: Bool { didSet { save("showChargingBolt", showChargingBolt) } }
    var showTimeRemaining: Bool { didSet { save("showTimeRemaining", showTimeRemaining) } }
    var hidePercentWhenFull: Bool { didSet { save("hidePercentWhenFull", hidePercentWhenFull) } }
    /// Bu seviyenin altında ikon turuncu olur.
    var lowLevel: Int { didSet { save("lowLevel", lowLevel) } }
    /// Bu seviyenin altında ikon kırmızı olur.
    var criticalLevel: Int { didSet { save("criticalLevel", criticalLevel) } }
    var iconTint: MenuBarTint { didSet { save("iconTint", iconTint.rawValue) } }
    var percentFormat: PercentFormat { didSet { save("percentFormat", percentFormat.rawValue) } }
    var boldMenuBarText: Bool { didSet { save("boldMenuBarText", boldMenuBarText) } }
    var showMacBatteryInMenuBar: Bool { didSet { save("showMacBatteryInMenuBar", showMacBatteryInMenuBar) } }

    // Menü çubuğunda bağlı cihazlar
    var showDevicesInMenuBar: Bool { didSet { save("showDevicesInMenuBar", showDevicesInMenuBar) } }
    /// Kullanıcının seçtiği cihaz adları (yalnızca `menuBarDevicesCustomized` iken kullanılır).
    var menuBarDeviceNames: [String] { didSet { save("menuBarDeviceNames", menuBarDeviceNames) } }
    /// false: iPhone'lar otomatik gösterilir.
    var menuBarDevicesCustomized: Bool { didSet { save("menuBarDevicesCustomized", menuBarDevicesCustomized) } }
    /// Bağlı olmayan cihazların son bilinen değerini soluk göster.
    var showLastKnownDevices: Bool { didSet { save("showLastKnownDevices", showLastKnownDevices) } }
    var deviceShowIcon: Bool { didSet { save("deviceShowIcon", deviceShowIcon) } }
    var devicesOnLeft: Bool { didSet { save("devicesOnLeft", devicesOnLeft) } }

    // Panel
    var accent: PanelAccent { didSet { save("accent", accent.rawValue) } }
    var panelAppearance: PanelAppearance { didSet { save("panelAppearance", panelAppearance.rawValue) } }
    var showThresholdTicks: Bool { didSet { save("showThresholdTicks", showThresholdTicks) } }
    var showInfoSection: Bool { didSet { save("showInfoSection", showInfoSection) } }
    var showEnergySection: Bool { didSet { save("showEnergySection", showEnergySection) } }
    var showDevicesSection: Bool { didSet { save("showDevicesSection", showDevicesSection) } }
    var showHistorySection: Bool { didSet { save("showHistorySection", showHistorySection) } }
    var infoExpanded: Bool { didSet { save("infoExpanded", infoExpanded, notify: false) } }
    var energyExpanded: Bool { didSet { save("energyExpanded", energyExpanded, notify: false) } }
    var devicesExpanded: Bool { didSet { save("devicesExpanded", devicesExpanded, notify: false) } }
    var historyExpanded: Bool { didSet { save("historyExpanded", historyExpanded, notify: false) } }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Amper: oturum açılışında başlatma ayarlanamadı: \(error)")
            }
        }
    }

    init() {
        let d = UserDefaults.standard
        func bool(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }
        iconStyle = IconStyle(rawValue: d.string(forKey: "iconStyle") ?? "") ?? .pill
        colorMode = ColorMode(rawValue: d.string(forKey: "colorMode") ?? "") ?? .smart
        showChargingBolt = bool("showChargingBolt", true)
        showTimeRemaining = bool("showTimeRemaining", false)
        hidePercentWhenFull = bool("hidePercentWhenFull", false)
        lowLevel = d.object(forKey: "lowLevel") as? Int ?? 20
        criticalLevel = d.object(forKey: "criticalLevel") as? Int ?? 10
        iconTint = MenuBarTint(rawValue: d.string(forKey: "iconTint") ?? "") ?? .green
        percentFormat = PercentFormat(rawValue: d.string(forKey: "percentFormat") ?? "") ?? .trailing
        boldMenuBarText = bool("boldMenuBarText", true)
        showMacBatteryInMenuBar = bool("showMacBatteryInMenuBar", true)
        showDevicesInMenuBar = bool("showDevicesInMenuBar", true)
        menuBarDeviceNames = d.stringArray(forKey: "menuBarDeviceNames") ?? []
        menuBarDevicesCustomized = bool("menuBarDevicesCustomized", false)
        showLastKnownDevices = bool("showLastKnownDevices", true)
        deviceShowIcon = bool("deviceShowIcon", true)
        devicesOnLeft = bool("devicesOnLeft", true)

        accent = PanelAccent(rawValue: d.string(forKey: "accent") ?? "") ?? .automatic
        panelAppearance = PanelAppearance(rawValue: d.string(forKey: "panelAppearance") ?? "") ?? .system
        showThresholdTicks = bool("showThresholdTicks", true)
        showInfoSection = bool("showInfoSection", true)
        showEnergySection = bool("showEnergySection", true)
        showDevicesSection = bool("showDevicesSection", true)
        showHistorySection = bool("showHistorySection", true)
        infoExpanded = bool("infoExpanded", false)
        energyExpanded = bool("energyExpanded", false)
        devicesExpanded = bool("devicesExpanded", true)
        historyExpanded = bool("historyExpanded", false)

        // 1.4.0'da son cihaz kapatılınca ana anahtar da kapanıyordu ve seçim takılı kalıyordu.
        // Bir kereliğine otomatik iPhone seçimine ve açık anahtara dön.
        if d.integer(forKey: "settingsVersion") < 2 {
            showDevicesInMenuBar = true
            menuBarDeviceNames = []
            menuBarDevicesCustomized = false
            d.set(2, forKey: "settingsVersion")
        }
    }

    /// Menü çubuğunda gösterilecek cihazlar (pil bilgisi olanlar).
    func menuBarDevices(from list: [ConnectedDevice]) -> [ConnectedDevice] {
        guard showDevicesInMenuBar else { return [] }
        let usable = list.filter { $0.level != nil && ($0.isLive || showLastKnownDevices) }
        if !menuBarDevicesCustomized {
            return usable.filter { $0.symbol == "iphone" }
        }
        return menuBarDeviceNames.compactMap { name in usable.first { $0.name == name } }
    }

    /// Bir cihazı menü çubuğunda gösterir/gizler. İlk değişiklikte otomatik seçim
    /// (iPhone'lar) açık bir listeye dönüştürülür; ana anahtara dokunulmaz.
    func setMenuBarDevice(_ name: String, shown: Bool, available: [ConnectedDevice]) {
        var names = menuBarDevicesCustomized
            ? menuBarDeviceNames
            : available.filter { $0.symbol == "iphone" && $0.level != nil }.map(\.name)
        names.removeAll { $0 == name }
        if shown { names.append(name) }
        menuBarDeviceNames = names
        menuBarDevicesCustomized = true
    }

    func resetMenuBarDevices() {
        menuBarDeviceNames = []
        menuBarDevicesCustomized = false
    }

    /// - Parameter notify: false ise menü çubuğu/panel ayarları yeniden uygulanmaz
    ///   (ör. paneldeki bir bölümü açıp kapatmak yalnızca durumu kaydeder).
    private func save(_ key: String, _ value: Any, notify: Bool = true) {
        defaults.set(value, forKey: key)
        if notify { onChange?() }
    }
}
