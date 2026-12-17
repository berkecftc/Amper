import Foundation
import ServiceManagement

enum IconStyle: String, CaseIterable, Identifiable {
    case percentInside, percentBeside, batteryOnly, percentOnly
    var id: String { rawValue }
    var title: String {
        switch self {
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

    // Panel
    var accent: PanelAccent { didSet { save("accent", accent.rawValue) } }
    var panelAppearance: PanelAppearance { didSet { save("panelAppearance", panelAppearance.rawValue) } }
    var showThresholdTicks: Bool { didSet { save("showThresholdTicks", showThresholdTicks) } }
    var showInfoSection: Bool { didSet { save("showInfoSection", showInfoSection) } }
    var showEnergySection: Bool { didSet { save("showEnergySection", showEnergySection) } }
    var showDevicesSection: Bool { didSet { save("showDevicesSection", showDevicesSection) } }
    var showHistorySection: Bool { didSet { save("showHistorySection", showHistorySection) } }
    var infoExpanded: Bool { didSet { save("infoExpanded", infoExpanded) } }
    var energyExpanded: Bool { didSet { save("energyExpanded", energyExpanded) } }
    var devicesExpanded: Bool { didSet { save("devicesExpanded", devicesExpanded) } }
    var historyExpanded: Bool { didSet { save("historyExpanded", historyExpanded) } }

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
        iconStyle = IconStyle(rawValue: d.string(forKey: "iconStyle") ?? "") ?? .percentInside
        colorMode = ColorMode(rawValue: d.string(forKey: "colorMode") ?? "") ?? .smart
        showChargingBolt = bool("showChargingBolt", true)
        showTimeRemaining = bool("showTimeRemaining", false)
        hidePercentWhenFull = bool("hidePercentWhenFull", false)
        lowLevel = d.object(forKey: "lowLevel") as? Int ?? 20
        criticalLevel = d.object(forKey: "criticalLevel") as? Int ?? 10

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
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: key)
        onChange?()
    }
}
