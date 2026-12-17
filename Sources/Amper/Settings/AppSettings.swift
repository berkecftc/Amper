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

/// Kullanıcı tercihleri; UserDefaults'ta saklanır.
@MainActor
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored var onChange: (() -> Void)?

    var iconStyle: IconStyle { didSet { save("iconStyle", iconStyle.rawValue) } }
    var colorMode: ColorMode { didSet { save("colorMode", colorMode.rawValue) } }
    var showChargingBolt: Bool { didSet { save("showChargingBolt", showChargingBolt) } }
    var showTimeRemaining: Bool { didSet { save("showTimeRemaining", showTimeRemaining) } }
    var hidePercentWhenFull: Bool { didSet { save("hidePercentWhenFull", hidePercentWhenFull) } }
    /// Bu seviyenin altında ikon turuncu olur.
    var lowLevel: Int { didSet { save("lowLevel", lowLevel) } }
    /// Bu seviyenin altında ikon kırmızı olur.
    var criticalLevel: Int { didSet { save("criticalLevel", criticalLevel) } }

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
        iconStyle = IconStyle(rawValue: d.string(forKey: "iconStyle") ?? "") ?? .percentInside
        colorMode = ColorMode(rawValue: d.string(forKey: "colorMode") ?? "") ?? .smart
        showChargingBolt = d.object(forKey: "showChargingBolt") as? Bool ?? true
        showTimeRemaining = d.object(forKey: "showTimeRemaining") as? Bool ?? false
        hidePercentWhenFull = d.object(forKey: "hidePercentWhenFull") as? Bool ?? false
        lowLevel = d.object(forKey: "lowLevel") as? Int ?? 20
        criticalLevel = d.object(forKey: "criticalLevel") as? Int ?? 10
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: key)
        onChange?()
    }
}
