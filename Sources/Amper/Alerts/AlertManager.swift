import AppKit
import UserNotifications

enum AlertKind: String, Codable, CaseIterable, Identifiable {
    case below, above, pluggedIn, unplugged, fullyCharged, chargingPaused, deviceLow, highTemperature, healthBelow
    var id: String { rawValue }

    var title: String {
        switch self {
        case .below: "Pil seviyesi düşünce"
        case .above: "Şarj limitine ulaşınca"
        case .pluggedIn: "Şarj aleti takılınca"
        case .unplugged: "Şarj aleti çıkarılınca"
        case .fullyCharged: "Tamamen şarj olunca"
        case .chargingPaused: "Şarj duraklatılınca"
        case .deviceLow: "Bağlı cihazın pili düşünce"
        case .highTemperature: "Pil ısınınca"
        case .healthBelow: "Pil sağlığı düşünce"
        }
    }

    var symbol: String {
        switch self {
        case .below: "battery.25percent"
        case .above: "battery.75percent"
        case .pluggedIn: "powerplug.fill"
        case .unplugged: "powerplug"
        case .fullyCharged: "battery.100percent.bolt"
        case .chargingPaused: "leaf.fill"
        case .deviceLow: "airpodspro"
        case .highTemperature: "thermometer.high"
        case .healthBelow: "heart.text.square"
        }
    }

    var usesThreshold: Bool { [.below, .above, .deviceLow, .highTemperature, .healthBelow].contains(self) }
    var canRepeat: Bool { [.below, .above, .deviceLow, .highTemperature].contains(self) }
    var unit: String { self == .highTemperature ? "°C" : "%" }
    var range: ClosedRange<Int> { self == .highTemperature ? 30...60 : 1...100 }

    var defaultThreshold: Int {
        switch self {
        case .below: 20
        case .above: 80
        case .deviceLow: 15
        case .highTemperature: 40
        case .healthBelow: 80
        default: 0
        }
    }
}

enum AlertStyle: String, Codable, CaseIterable, Identifiable {
    case notification, screen, both
    var id: String { rawValue }
    var title: String {
        switch self {
        case .notification: "Bildirim"
        case .screen: "Ekranda"
        case .both: "İkisi de"
        }
    }
}

struct AlertRule: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: AlertKind
    var threshold: Int
    var enabled = true
    /// Sistem sesi adı; "" = sessiz.
    var sound = "Glass"
    /// Koşul sürerken kaç dakikada bir tekrar edilsin (0 = tekrar yok).
    var repeatMinutes = 0
    var style: AlertStyle = .notification

    init(kind: AlertKind, threshold: Int? = nil, enabled: Bool = true, sound: String = "Glass",
         repeatMinutes: Int = 0, style: AlertStyle = .notification) {
        self.kind = kind
        self.threshold = threshold ?? kind.defaultThreshold
        self.enabled = enabled
        self.sound = sound
        self.repeatMinutes = repeatMinutes
        self.style = style
    }

    /// Eski sürümün kayıtlarını da okuyabilmek için alanlar isteğe bağlı çözülür.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try c.decode(AlertKind.self, forKey: .kind)
        threshold = try c.decodeIfPresent(Int.self, forKey: .threshold) ?? kind.defaultThreshold
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        if let s = try c.decodeIfPresent(String.self, forKey: .sound) {
            sound = s
        } else {
            sound = (try c.decodeIfPresent(Bool.self, forKey: .playSound) ?? true) ? "Glass" : ""
        }
        repeatMinutes = try c.decodeIfPresent(Int.self, forKey: .repeatMinutes) ?? 0
        style = try c.decodeIfPresent(AlertStyle.self, forKey: .style) ?? .notification
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kind, forKey: .kind)
        try c.encode(threshold, forKey: .threshold)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(sound, forKey: .sound)
        try c.encode(repeatMinutes, forKey: .repeatMinutes)
        try c.encode(style, forKey: .style)
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, threshold, enabled, sound, playSound, repeatMinutes, style
    }

    var summary: String {
        switch kind {
        case .below: "Pil %\(threshold) altına düşünce"
        case .above: "Şarj %\(threshold) seviyesine ulaşınca"
        case .deviceLow: "Bir cihazın pili %\(threshold) altına düşünce"
        case .highTemperature: "Pil sıcaklığı \(threshold) °C üstüne çıkınca"
        case .healthBelow: "Pil sağlığı %\(threshold) altına düşünce"
        default: kind.title
        }
    }
}

/// Juicy tarzı şarj bildirimleri: kullanıcı tanımlı kuralları değerlendirir,
/// bildirim ve/veya ekranda büyük uyarı gösterir, istenen sesi çalar.
@MainActor
@Observable
final class AlertManager: NSObject {
    var rules: [AlertRule] { didSet { saveRules() } }
    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    /// Eşik uyarıları bir kez tetiklenir, koşul ortadan kalkınca yeniden kurulur.
    @ObservationIgnored private var armed: [String: Bool] = [:]
    @ObservationIgnored private var lastFired: [String: Date] = [:]
    @ObservationIgnored private var last: BatteryInfo?
    @ObservationIgnored var criticalLevel = 10
    @ObservationIgnored private let center: UNUserNotificationCenter? =
        Bundle.main.bundleIdentifier != nil ? UNUserNotificationCenter.current() : nil

    static let defaultRules: [AlertRule] = [
        AlertRule(kind: .below, threshold: 20, sound: "Glass"),
        AlertRule(kind: .below, threshold: 10, sound: "Sosumi", repeatMinutes: 5, style: .both),
        AlertRule(kind: .above, threshold: 80, enabled: false, sound: "Hero"),
        AlertRule(kind: .pluggedIn, sound: "Pop"),
        AlertRule(kind: .unplugged, enabled: false, sound: ""),
        AlertRule(kind: .fullyCharged, sound: "Hero"),
        AlertRule(kind: .chargingPaused, enabled: false, sound: ""),
        AlertRule(kind: .deviceLow, threshold: 15, sound: "Tink"),
        AlertRule(kind: .highTemperature, threshold: 40, sound: "Funk"),
    ]

    static let availableSounds: [String] = {
        let dir = URL(fileURLWithPath: "/System/Library/Sounds")
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        return files.map { ($0 as NSString).deletingPathExtension }.sorted()
    }()

    static let repeatOptions = [0, 2, 5, 10, 15, 30]

    override init() {
        // 1.0 kurallarında yeni uyarı türleri yoktu; bir kereliğine yeni varsayılanlara geç.
        let isCurrent = UserDefaults.standard.integer(forKey: "alertRulesVersion") >= 2
        if isCurrent, let data = UserDefaults.standard.data(forKey: "alertRules"),
           let saved = try? JSONDecoder().decode([AlertRule].self, from: data) {
            rules = saved
        } else {
            rules = Self.defaultRules
        }
        super.init()
        UserDefaults.standard.set(2, forKey: "alertRulesVersion")
        saveRules()
        center?.delegate = self
    }

    func requestAuthorization() {
        guard let center else { return }
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in
            Task { @MainActor in self.refreshAuthorization() }
        }
    }

    func refreshAuthorization() {
        center?.getNotificationSettings { settings in
            let status = settings.authorizationStatus
            Task { @MainActor in self.authorization = status }
        }
    }

    func addRule(_ kind: AlertKind) {
        rules.append(AlertRule(kind: kind))
    }

    /// Paneldeki eşik çizgileri için etkin seviye eşikleri.
    var levelTicks: [Int] {
        Array(Set(rules.filter { $0.enabled && ($0.kind == .below || $0.kind == .above) }.map(\.threshold))).sorted()
    }

    // MARK: - Değerlendirme

    func evaluate(_ info: BatteryInfo) {
        guard info.hasBattery else { return }
        defer { last = info }

        for rule in rules where rule.enabled {
            switch rule.kind {
            case .below:
                let active = !info.isPluggedIn && info.level <= rule.threshold
                check(rule, active: active) {
                    Alert(title: "Pil azalıyor: %\(info.level)",
                          body: "Şarj aletini takın." + remaining(info),
                          symbol: "battery.25percent",
                          tint: info.level <= criticalLevel ? .systemRed : .systemOrange)
                }
            case .above:
                let active = info.isPluggedIn && info.level >= rule.threshold
                check(rule, active: active) {
                    Alert(title: "Şarj limitine ulaşıldı: %\(info.level)",
                          body: "Pil ömrünü korumak için şarj aletini çıkarabilirsiniz.",
                          symbol: "leaf.fill", tint: .systemGreen)
                }
            case .fullyCharged:
                check(rule, active: info.isFull) {
                    Alert(title: "Pil tamamen doldu",
                          body: "%100 · Şarj aletini çıkarabilirsiniz.",
                          symbol: "battery.100percent", tint: .systemGreen)
                }
            case .chargingPaused:
                check(rule, active: info.isChargingPaused) {
                    Alert(title: "Şarj %\(info.level) seviyesinde duraklatıldı",
                          body: "macOS pili korumak için şarjı durdurdu.",
                          symbol: "leaf.fill", tint: .systemGreen)
                }
            case .highTemperature:
                let active = (info.temperature ?? 0) >= Double(rule.threshold)
                check(rule, active: active) {
                    Alert(title: String(format: "Pil sıcaklığı yüksek: %.0f °C", info.temperature ?? 0),
                          body: "Mac'inizi serin bir yere alın, ağır işleri azaltın.",
                          symbol: "thermometer.high", tint: .systemRed)
                }
            case .healthBelow:
                let active = (info.healthPercent ?? 100) < Double(rule.threshold)
                check(rule, active: active) {
                    Alert(title: "Pil sağlığı %\(rule.threshold) altına düştü",
                          body: String(format: "Azami kapasite %%%.1f · %@", info.healthPercent ?? 0, info.conditionText),
                          symbol: "heart.text.square", tint: .systemOrange)
                }
            case .pluggedIn:
                if let last, !last.isPluggedIn, info.isPluggedIn {
                    var body = "%\(info.level)"
                    if let m = info.timeToFull { body += " · Dolmasına \(Format.duration(m))" }
                    if let w = info.adapterWatts { body += " · \(w) W adaptör" }
                    fire(rule, Alert(title: "Şarj oluyor", body: body, symbol: "bolt.fill", tint: .systemGreen))
                }
            case .unplugged:
                if let last, last.isPluggedIn, !info.isPluggedIn {
                    fire(rule, Alert(title: "Pil gücüne geçildi",
                                     body: "%\(info.level)." + remaining(info),
                                     symbol: "powerplug", tint: .systemBlue))
                }
            case .deviceLow:
                break // evaluateDevices ile değerlendirilir
            }
        }
    }

    func evaluateDevices(_ devices: [ConnectedDevice]) {
        for rule in rules where rule.enabled && rule.kind == .deviceLow {
            for device in devices {
                guard let level = device.level else { continue }
                check(rule, key: "\(rule.id)-\(device.name)", active: level <= rule.threshold) {
                    Alert(title: "\(device.name) pili azalıyor: %\(level)",
                          body: device.detail ?? "Cihazı şarja takmayı unutmayın.",
                          symbol: device.symbol, tint: .systemOrange)
                }
            }
        }
    }

    struct Alert {
        var title: String
        var body: String
        var symbol: String
        var tint: NSColor
    }

    private func check(_ rule: AlertRule, key: String? = nil, active: Bool, make: () -> Alert) {
        let key = key ?? rule.id.uuidString
        if !active {
            armed[key] = true
            lastFired[key] = nil
            return
        }
        if armed[key] ?? true {
            fire(rule, make())
            armed[key] = false
            lastFired[key] = Date()
        } else if rule.repeatMinutes > 0, rule.kind.canRepeat,
                  let t = lastFired[key], Date().timeIntervalSince(t) >= Double(rule.repeatMinutes * 60) {
            fire(rule, make())
            lastFired[key] = Date()
        }
    }

    private func remaining(_ info: BatteryInfo) -> String {
        guard let m = info.timeToEmpty else { return "" }
        return " Tahmini kalan süre: \(Format.duration(m))."
    }

    func sendTest(style: AlertStyle = .both) {
        var rule = AlertRule(kind: .below)
        rule.style = style
        fire(rule, Alert(title: "Amper test uyarısı", body: "Bildirimler ve ekran uyarıları çalışıyor.",
                         symbol: "bolt.fill", tint: .systemGreen))
    }

    func fire(_ rule: AlertRule, _ alert: Alert) {
        if !rule.sound.isEmpty { NSSound(named: NSSound.Name(rule.sound))?.play() }
        if rule.style != .notification {
            AlertHUD.show(alert)
        }
        if rule.style != .screen {
            guard let center else {
                NSLog("Amper uyarısı: \(alert.title) — \(alert.body)")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.interruptionLevel = .timeSensitive
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }

    private func saveRules() {
        if let data = try? JSONEncoder().encode(rules) {
            UserDefaults.standard.set(data, forKey: "alertRules")
        }
    }
}

extension AlertManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}
