import AppKit
import UserNotifications

enum AlertKind: String, Codable, CaseIterable, Identifiable {
    case below, above, pluggedIn, unplugged, fullyCharged, chargingPaused, deviceLow, highTemperature, healthBelow
    var id: String { rawValue }

    var title: String {
        switch self {
        case .below: "Düşük pil"
        case .above: "Şarj seviyesine ulaşınca"
        case .pluggedIn: "Şarj aleti takılınca"
        case .unplugged: "Şarj aleti çıkarılınca"
        case .fullyCharged: "Tamamen şarj olunca"
        case .chargingPaused: "Şarj limiti devreye girince"
        case .deviceLow: "Bağlı cihazın pili düşünce"
        case .highTemperature: "Pil ısınınca"
        case .healthBelow: "Pil sağlığı düşünce"
        }
    }

    var symbol: String {
        switch self {
        case .below: "battery.25percent"
        case .above: "battery.100percent.bolt"
        case .pluggedIn: "powerplug.fill"
        case .unplugged: "powerplug"
        case .fullyCharged: "battery.100percent"
        case .chargingPaused: "leaf.fill"
        case .deviceLow: "airpodspro"
        case .highTemperature: "thermometer.high"
        case .healthBelow: "heart.text.square"
        }
    }

    var tint: NSColor {
        switch self {
        case .below, .highTemperature: .systemRed
        case .deviceLow, .healthBelow: .systemOrange
        case .unplugged: .systemBlue
        default: .systemGreen
        }
    }

    var usesThreshold: Bool { [.below, .above, .deviceLow, .highTemperature, .healthBelow].contains(self) }
    var canRepeat: Bool { [.below, .above, .deviceLow, .highTemperature].contains(self) }
    var unit: String { self == .highTemperature ? "°C" : "%" }
    var range: ClosedRange<Int> { self == .highTemperature ? 30...60 : 1...100 }

    func format(_ value: Int) -> String { unit == "%" ? "%\(value)" : "\(value) °C" }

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

/// Ekrandaki büyük uyarının yeri.
enum ScreenPosition: String, Codable, CaseIterable, Identifiable {
    case none, center, top, topRight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: "Kapalı"
        case .center: "Ekranın ortası"
        case .top: "Ekranın üstü"
        case .topRight: "Sağ üst köşe"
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
    /// macOS Bildirim Merkezi'ne de gönder.
    var systemNotification = true
    /// Ekrandaki büyük uyarının yeri.
    var screenPosition: ScreenPosition = .none
    /// Ekranın kenarlarında renkli parlama.
    var borderGlow = false
    /// Ekran uyarısı ve parlama kaç saniye kalsın.
    var duration = 6

    init(kind: AlertKind, threshold: Int? = nil, enabled: Bool = true, sound: String = "Glass",
         repeatMinutes: Int = 0, systemNotification: Bool = true, screenPosition: ScreenPosition = .none,
         borderGlow: Bool = false, duration: Int = 6) {
        self.kind = kind
        self.threshold = threshold ?? kind.defaultThreshold
        self.enabled = enabled
        self.sound = sound
        self.repeatMinutes = repeatMinutes
        self.systemNotification = systemNotification
        self.screenPosition = screenPosition
        self.borderGlow = borderGlow
        self.duration = duration
    }

    /// Eski sürümlerin kayıtlarını da okuyabilmek için alanlar isteğe bağlı çözülür.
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
        duration = try c.decodeIfPresent(Int.self, forKey: .duration) ?? 6
        borderGlow = try c.decodeIfPresent(Bool.self, forKey: .borderGlow) ?? false
        if let position = try c.decodeIfPresent(ScreenPosition.self, forKey: .screenPosition) {
            screenPosition = position
            systemNotification = try c.decodeIfPresent(Bool.self, forKey: .systemNotification) ?? true
        } else {
            // 1.1 sürümündeki "style" alanından dönüştür
            let style = try c.decodeIfPresent(String.self, forKey: .style) ?? "notification"
            screenPosition = style == "notification" ? .none : .top
            systemNotification = style != "screen"
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kind, forKey: .kind)
        try c.encode(threshold, forKey: .threshold)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(sound, forKey: .sound)
        try c.encode(repeatMinutes, forKey: .repeatMinutes)
        try c.encode(systemNotification, forKey: .systemNotification)
        try c.encode(screenPosition, forKey: .screenPosition)
        try c.encode(borderGlow, forKey: .borderGlow)
        try c.encode(duration, forKey: .duration)
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, threshold, enabled, sound, playSound, repeatMinutes, style
        case systemNotification, screenPosition, borderGlow, duration
    }

    /// Juicy tarzı özet: "Ekranın ortası • Kenar parlaması • Ses"
    var effectsSummary: String {
        var parts: [String] = []
        if screenPosition != .none { parts.append(screenPosition.title) }
        if borderGlow { parts.append("Kenar parlaması") }
        if !sound.isEmpty { parts.append("Ses") }
        if systemNotification { parts.append("Bildirim") }
        if repeatMinutes > 0 && kind.canRepeat { parts.append("\(repeatMinutes) dk'da bir") }
        return parts.isEmpty ? "Sessiz" : parts.joined(separator: " • ")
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

/// Juicy tarzı şarj bildirimleri: kullanıcı tanımlı kuralları değerlendirir;
/// bildirim, ekran uyarısı, kenar parlaması ve ses ile haber verir.
@MainActor
@Observable
final class AlertManager: NSObject {
    var rules: [AlertRule] { didSet { saveRules() } }
    /// Tüm uyarıların ana anahtarı.
    var alertsEnabled: Bool { didSet { UserDefaults.standard.set(alertsEnabled, forKey: "alertsEnabled") } }
    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    /// Eşik uyarıları bir kez tetiklenir, koşul ortadan kalkınca yeniden kurulur.
    @ObservationIgnored private var armed: [String: Bool] = [:]
    @ObservationIgnored private var lastFired: [String: Date] = [:]
    @ObservationIgnored private var last: BatteryInfo?
    @ObservationIgnored var criticalLevel = 10
    @ObservationIgnored private let center: UNUserNotificationCenter? =
        Bundle.main.bundleIdentifier != nil ? UNUserNotificationCenter.current() : nil

    static let defaultRules: [AlertRule] = [
        AlertRule(kind: .below, threshold: 20, sound: "Glass", screenPosition: .top),
        AlertRule(kind: .below, threshold: 10, sound: "Sosumi", repeatMinutes: 5, screenPosition: .center, borderGlow: true),
        AlertRule(kind: .below, threshold: 5, sound: "Sosumi", repeatMinutes: 2, screenPosition: .center, borderGlow: true, duration: 10),
        AlertRule(kind: .above, threshold: 80, enabled: false, sound: "Hero", screenPosition: .top),
        AlertRule(kind: .pluggedIn, sound: "Pop", systemNotification: false, screenPosition: .topRight, duration: 3),
        AlertRule(kind: .unplugged, enabled: false, sound: "", systemNotification: false, screenPosition: .topRight, duration: 3),
        AlertRule(kind: .fullyCharged, sound: "Hero", screenPosition: .top),
        AlertRule(kind: .chargingPaused, enabled: false, sound: "", screenPosition: .topRight),
        AlertRule(kind: .deviceLow, threshold: 15, sound: "Tink", screenPosition: .top),
        AlertRule(kind: .highTemperature, threshold: 40, sound: "Funk", screenPosition: .center, borderGlow: true),
        AlertRule(kind: .healthBelow, threshold: 80, enabled: false, sound: ""),
    ]

    static let availableSounds: [String] = {
        let dir = URL(fileURLWithPath: "/System/Library/Sounds")
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        return files.map { ($0 as NSString).deletingPathExtension }.sorted()
    }()

    static let repeatOptions = [0, 2, 5, 10, 15, 30]

    override init() {
        let d = UserDefaults.standard
        // Önceki sürümlerde yeni uyarı türleri/efektleri yoktu; bir kereliğine yeni varsayılanlara geç.
        let isCurrent = d.integer(forKey: "alertRulesVersion") >= 3
        if isCurrent, let data = d.data(forKey: "alertRules"),
           let saved = try? JSONDecoder().decode([AlertRule].self, from: data) {
            rules = saved
        } else {
            rules = Self.defaultRules
        }
        alertsEnabled = d.object(forKey: "alertsEnabled") as? Bool ?? true
        super.init()
        d.set(3, forKey: "alertRulesVersion")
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

    @discardableResult
    func addRule(_ kind: AlertKind) -> AlertRule {
        var rule = AlertRule(kind: kind, screenPosition: .top)
        if kind == .below {
            // Var olan eşiklerin altında yeni bir eşik öner
            let used = Set(rules.filter { $0.kind == .below }.map(\.threshold))
            rule.threshold = [15, 25, 30, 3, 40, 50].first { !used.contains($0) } ?? 15
        } else if kind == .above {
            let used = Set(rules.filter { $0.kind == .above }.map(\.threshold))
            rule.threshold = [80, 90, 100, 70, 60].first { !used.contains($0) } ?? 90
        }
        rules.append(rule)
        return rule
    }

    /// Paneldeki eşik çizgileri için etkin seviye eşikleri.
    var levelTicks: [Int] {
        Array(Set(rules.filter { $0.enabled && ($0.kind == .below || $0.kind == .above) }.map(\.threshold))).sorted()
    }

    // MARK: - Değerlendirme

    func evaluate(_ info: BatteryInfo) {
        guard info.hasBattery else { return }
        defer { last = info }
        guard alertsEnabled else { return }

        for rule in rules where rule.enabled {
            switch rule.kind {
            case .below:
                let active = !info.isPluggedIn && info.level <= rule.threshold
                check(rule, active: active) {
                    Alert(title: "Pil azalıyor", body: "Şarj aletini takın." + remaining(info),
                          big: "%\(info.level)", symbol: "battery.25percent",
                          tint: info.level <= criticalLevel ? .systemRed : .systemOrange)
                }
            case .above:
                let active = info.isPluggedIn && info.level >= rule.threshold
                check(rule, active: active) {
                    Alert(title: "Şarj %\(rule.threshold) seviyesine ulaştı",
                          body: "Pil ömrünü korumak için şarj aletini çıkarabilirsiniz.",
                          big: "%\(info.level)", symbol: "battery.100percent.bolt", tint: .systemGreen)
                }
            case .fullyCharged:
                check(rule, active: info.isFull) {
                    Alert(title: "Pil tamamen doldu", body: "Şarj aletini çıkarabilirsiniz.",
                          big: "%100", symbol: "battery.100percent", tint: .systemGreen)
                }
            case .chargingPaused:
                check(rule, active: info.isChargingPaused) {
                    Alert(title: "Şarj limiti devrede",
                          body: "Pili korumak için şarj %\(info.level) seviyesinde durduruldu.",
                          big: "%\(info.level)", symbol: "leaf.fill", tint: .systemGreen)
                }
            case .highTemperature:
                let active = (info.temperature ?? 0) >= Double(rule.threshold)
                check(rule, active: active) {
                    Alert(title: "Pil sıcaklığı yüksek",
                          body: "Mac'inizi serin bir yere alın, ağır işleri azaltın.",
                          big: String(format: "%.0f°", info.temperature ?? 0), symbol: "thermometer.high", tint: .systemRed)
                }
            case .healthBelow:
                let active = (info.healthPercent ?? 100) < Double(rule.threshold)
                check(rule, active: active) {
                    Alert(title: "Pil sağlığı %\(rule.threshold) altına düştü",
                          body: "Azami kapasite · \(info.conditionText)",
                          big: String(format: "%%%.0f", info.healthPercent ?? 0), symbol: "heart.text.square", tint: .systemOrange)
                }
            case .pluggedIn:
                if let last, !last.isPluggedIn, info.isPluggedIn {
                    var body = info.timeToFull.map { "Dolmasına \(Format.duration($0))" } ?? "Şarj başladı"
                    if let w = info.adapterWatts { body += " · \(w) W adaptör" }
                    fire(rule, Alert(title: "Şarj oluyor", body: body, big: "%\(info.level)",
                                     symbol: "bolt.fill", tint: .systemGreen))
                }
            case .unplugged:
                if let last, last.isPluggedIn, !info.isPluggedIn {
                    fire(rule, Alert(title: "Pil gücüne geçildi",
                                     body: info.timeToEmpty.map { "Kalan süre \(Format.duration($0))" } ?? "Pil kullanılıyor",
                                     big: "%\(info.level)", symbol: "powerplug", tint: .systemBlue))
                }
            case .deviceLow:
                break // evaluateDevices ile değerlendirilir
            }
        }
    }

    func evaluateDevices(_ devices: [ConnectedDevice]) {
        guard alertsEnabled else { return }
        for rule in rules where rule.enabled && rule.kind == .deviceLow {
            for device in devices {
                // Bağlı olmayan cihazın eski değeriyle uyarı verme.
                guard device.isLive, let level = device.level else { continue }
                check(rule, key: "\(rule.id)-\(device.name)", active: level <= rule.threshold) {
                    Alert(title: "\(device.name) pili azalıyor",
                          body: device.detail ?? "Cihazı şarja takmayı unutmayın.",
                          big: "%\(level)", symbol: device.symbol, tint: .systemOrange)
                }
            }
        }
    }

    struct Alert {
        var title: String
        var body: String
        /// Büyük gösterilen değer, ör. "%5"
        var big: String?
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
        // Uygulama açılırken zaten geçerli olan durum (ör. adaptörde %84 iken "%80'e ulaşınca")
        // her açılışta yeniden uyarı vermesin; yalnızca durum değiştiğinde uyar.
        // Düşük pil ve sıcaklık gibi tehlike uyarıları açılışta da verilir.
        if armed[key] == nil, ![.below, .deviceLow, .highTemperature].contains(rule.kind) {
            armed[key] = false
            lastFired[key] = Date()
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
        return " Kalan süre: \(Format.duration(m))."
    }

    /// Bir kuralın efektlerini örnek verilerle gösterir.
    func preview(_ rule: AlertRule) {
        let big = rule.kind.usesThreshold ? rule.kind.format(rule.threshold) : nil
        fire(rule, Alert(title: rule.summary, body: "Bu bir önizlemedir.", big: big,
                         symbol: rule.kind.symbol, tint: rule.kind.tint), force: true)
    }

    func sendTest(position: ScreenPosition, notification: Bool, glow: Bool = false) {
        let rule = AlertRule(kind: .pluggedIn, sound: "Glass", systemNotification: notification,
                             screenPosition: position, borderGlow: glow)
        fire(rule, Alert(title: "Amper test uyarısı", body: "Bildirimler ve ekran uyarıları çalışıyor.",
                         big: "%80", symbol: "bolt.fill", tint: .systemGreen), force: true)
    }

    func fire(_ rule: AlertRule, _ alert: Alert, force: Bool = false) {
        guard alertsEnabled || force else { return }
        if !rule.sound.isEmpty { NSSound(named: NSSound.Name(rule.sound))?.play() }
        let duration = TimeInterval(max(2, rule.duration))
        if rule.screenPosition != .none {
            ScreenAlert.show(alert, at: rule.screenPosition, duration: duration)
        }
        if rule.borderGlow {
            BorderGlow.show(color: alert.tint, duration: duration)
        }
        if rule.systemNotification {
            guard let center else {
                NSLog("Amper uyarısı: \(alert.title) — \(alert.body)")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = alert.big.map { "\(alert.title) · \($0)" } ?? alert.title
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
