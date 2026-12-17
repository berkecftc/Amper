import Foundation

/// Pilin tek bir andaki durumu.
struct BatteryInfo: Equatable {
    var hasBattery = false
    /// Şarj seviyesi (0-100).
    var level = 0
    var isCharging = false
    var isPluggedIn = false
    var isCharged = false
    /// Dakika cinsinden; hesaplanıyorsa veya bilinmiyorsa nil.
    var timeToEmpty: Int?
    var timeToFull: Int?

    var cycleCount: Int?
    var designCycleCount: Int?
    /// mAh
    var designCapacity: Int?
    /// mAh — pilin şu an tutabildiği en yüksek kapasite.
    var maxCapacity: Int?
    /// mAh
    var currentCapacity: Int?
    /// °C
    var temperature: Double?
    /// Volt
    var voltage: Double?
    /// Amper (deşarjda negatif)
    var amperage: Double?
    var adapterWatts: Int?
    var adapterName: String?
    /// IOKit'in bildirdiği durum ("Good", "Fair", "Poor", ...)
    var condition: String?
    var serial: String?
    var lowPowerMode = false
    /// Adaptör takılıyken şarjın neden durduğu (0 = durmadı).
    var notChargingReason: Int?

    /// Adaptör takılı, pil dolu değil ama şarj olmuyor (ör. macOS şarj limiti / optimize şarj).
    var isChargingPaused: Bool {
        isPluggedIn && !isCharging && !isCharged && level < 100
    }

    var isFull: Bool { isPluggedIn && (isCharged || level >= 100) && !isCharging }

    /// Tasarım kapasitesine göre azami kapasite yüzdesi.
    var healthPercent: Double? {
        guard let design = designCapacity, let max = maxCapacity, design > 0 else { return nil }
        return min(100, Double(max) / Double(design) * 100)
    }

    /// Watt cinsinden anlık güç; pozitif = pile giren, negatif = pilden çekilen.
    var power: Double? {
        guard let v = voltage, let a = amperage else { return nil }
        return v * a
    }

    var conditionText: String {
        if let health = healthPercent {
            switch condition?.lowercased() {
            case "poor", "check battery", "permanent failure": return "Servis Gerekli"
            case "fair": return "Servis Önerilir"
            default: break
            }
            return health >= 80 ? "Normal" : "Servis Önerilir"
        }
        switch condition?.lowercased() {
        case "good": return "Normal"
        case "fair": return "Servis Önerilir"
        case "poor", "check battery": return "Servis Gerekli"
        default: return "Bilinmiyor"
        }
    }

    var statusText: String {
        if !hasBattery { return "Pil bulunamadı" }
        if isCharging {
            if let m = timeToFull { return "Şarj oluyor · \(Format.duration(m)) içinde dolacak" }
            return "Şarj oluyor"
        }
        if isPluggedIn {
            return isChargingPaused ? "Şarj duraklatıldı · pil korunuyor" : "Tamamen şarjlı"
        }
        if let m = timeToEmpty { return "Pilde · \(Format.duration(m)) kaldı" }
        return "Pilde · süre hesaplanıyor"
    }
}

enum Format {
    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) dk" }
        return m == 0 ? "\(h) sa" : "\(h) sa \(m) dk"
    }

    static func shortDuration(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    static func watts(_ w: Double) -> String {
        String(format: "%.1f W", abs(w))
    }
}
