import Foundation
import UserNotifications

enum AlertKind: String, Codable, CaseIterable, Identifiable {
    case below, above, pluggedIn, unplugged, fullyCharged
    var id: String { rawValue }

    var title: String {
        switch self {
        case .below: "Pil şu seviyenin altına düşünce"
        case .above: "Şarj şu seviyeye ulaşınca"
        case .pluggedIn: "Şarj aleti takılınca"
        case .unplugged: "Şarj aleti çıkarılınca"
        case .fullyCharged: "Tamamen şarj olunca"
        }
    }

    var symbol: String {
        switch self {
        case .below: "battery.25percent"
        case .above: "battery.75percent"
        case .pluggedIn: "powerplug.fill"
        case .unplugged: "powerplug"
        case .fullyCharged: "battery.100percent.bolt"
        }
    }

    var usesThreshold: Bool { self == .below || self == .above }
}

struct AlertRule: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: AlertKind
    var threshold: Int = 20
    var enabled = true
    var playSound = true
}

/// Kullanıcı tanımlı pil uyarılarını değerlendirir ve bildirim gönderir.
@MainActor
@Observable
final class AlertManager: NSObject {
    var rules: [AlertRule] { didSet { saveRules() } }
    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    /// Eşik uyarıları bir kez tetiklenir, koşul ortadan kalkınca yeniden kurulur.
    @ObservationIgnored private var armed: [UUID: Bool] = [:]
    @ObservationIgnored private var last: BatteryInfo?
    @ObservationIgnored private let center: UNUserNotificationCenter? =
        Bundle.main.bundleIdentifier != nil ? UNUserNotificationCenter.current() : nil

    static let defaultRules: [AlertRule] = [
        AlertRule(kind: .below, threshold: 20),
        AlertRule(kind: .below, threshold: 10),
        AlertRule(kind: .above, threshold: 80, enabled: false),
        AlertRule(kind: .fullyCharged, threshold: 100, enabled: false),
        AlertRule(kind: .unplugged, threshold: 0, enabled: false, playSound: false),
    ]

    override init() {
        if let data = UserDefaults.standard.data(forKey: "alertRules"),
           let saved = try? JSONDecoder().decode([AlertRule].self, from: data) {
            rules = saved
        } else {
            rules = Self.defaultRules
        }
        super.init()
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
        let threshold = switch kind {
        case .below: 15
        case .above: 80
        default: 0
        }
        rules.append(AlertRule(kind: kind, threshold: threshold))
    }

    // MARK: - Değerlendirme

    func evaluate(_ info: BatteryInfo) {
        guard info.hasBattery else { return }
        defer { last = info }

        for rule in rules where rule.enabled {
            switch rule.kind {
            case .below:
                let active = !info.isPluggedIn && info.level <= rule.threshold
                fireIfArmed(rule, active: active) {
                    ("Pil azalıyor: %\(info.level)", "Şarj aletini takma zamanı." + remaining(info))
                }
            case .above:
                let active = info.isPluggedIn && info.level >= rule.threshold
                fireIfArmed(rule, active: active) {
                    ("Şarj %\(info.level) seviyesine ulaştı", "Pil ömrünü korumak için şarj aletini çıkarabilirsiniz.")
                }
            case .fullyCharged:
                let full = info.isPluggedIn && (info.isCharged || info.level >= 100)
                fireIfArmed(rule, active: full) {
                    ("Pil tamamen şarj oldu", "Şarj aletini çıkarabilirsiniz.")
                }
            case .pluggedIn:
                if let last, !last.isPluggedIn, info.isPluggedIn {
                    send(rule, title: "Şarj aleti takıldı", body: "Pil seviyesi %\(info.level)" + adapter(info))
                }
            case .unplugged:
                if let last, last.isPluggedIn, !info.isPluggedIn {
                    send(rule, title: "Şarj aleti çıkarıldı", body: "Pil seviyesi %\(info.level)." + remaining(info))
                }
            }
        }
    }

    private func fireIfArmed(_ rule: AlertRule, active: Bool, message: () -> (String, String)) {
        let isArmed = armed[rule.id] ?? true
        if active, isArmed {
            let (title, body) = message()
            send(rule, title: title, body: body)
            armed[rule.id] = false
        } else if !active {
            armed[rule.id] = true
        }
    }

    private func remaining(_ info: BatteryInfo) -> String {
        guard let m = info.timeToEmpty else { return "" }
        return " Tahmini kalan süre: \(Format.duration(m))."
    }

    private func adapter(_ info: BatteryInfo) -> String {
        guard let w = info.adapterWatts else { return "" }
        return " · \(w) W adaptör"
    }

    func sendTest() {
        send(AlertRule(kind: .below), title: "Amper test bildirimi", body: "Bildirimler çalışıyor 🔋")
    }

    private func send(_ rule: AlertRule, title: String, body: String) {
        guard let center else {
            NSLog("Amper uyarısı: \(title) — \(body)")
            return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if rule.playSound { content.sound = .default }
        content.interruptionLevel = .timeSensitive
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    private func saveRules() {
        if let data = try? JSONEncoder().encode(rules) {
            UserDefaults.standard.set(data, forKey: "alertRules")
        }
        // Silinen kuralların durumunu unut.
        armed = armed.filter { id, _ in rules.contains { $0.id == id } }
    }
}

extension AlertManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
