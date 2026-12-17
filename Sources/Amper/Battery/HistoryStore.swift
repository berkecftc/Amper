import Foundation

struct LevelSample: Codable, Identifiable, Equatable {
    var date: Date
    var level: Int
    var charging: Bool
    var id: Date { date }
}

struct HealthSnapshot: Codable, Identifiable, Equatable {
    var date: Date
    var healthPercent: Double
    var cycleCount: Int
    var maxCapacity: Int?
    var id: Date { date }
}

/// Şarj seviyesi geçmişini (son 7 gün) ve günlük pil sağlığı kayıtlarını saklar.
@MainActor
@Observable
final class HistoryStore {
    private(set) var samples: [LevelSample] = []
    private(set) var snapshots: [HealthSnapshot] = []

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let sampleInterval: TimeInterval = 5 * 60
    @ObservationIgnored private let sampleRetention: TimeInterval = 7 * 24 * 3600

    private struct Stored: Codable {
        var samples: [LevelSample]
        var snapshots: [HealthSnapshot]
    }

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Amper", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("history.json")
        load()
    }

    func record(_ info: BatteryInfo) {
        guard info.hasBattery else { return }
        var changed = false
        let now = Date()

        if let last = samples.last {
            if now.timeIntervalSince(last.date) >= sampleInterval
                || last.level != info.level
                || last.charging != info.isCharging {
                samples.append(LevelSample(date: now, level: info.level, charging: info.isCharging))
                changed = true
            }
        } else {
            samples.append(LevelSample(date: now, level: info.level, charging: info.isCharging))
            changed = true
        }

        let cutoff = now.addingTimeInterval(-sampleRetention)
        if let first = samples.first, first.date < cutoff {
            samples.removeAll { $0.date < cutoff }
            changed = true
        }

        if let health = info.healthPercent, let cycles = info.cycleCount {
            let snap = HealthSnapshot(date: now, healthPercent: health, cycleCount: cycles, maxCapacity: info.maxCapacity)
            if let last = snapshots.last, Calendar.current.isDate(last.date, inSameDayAs: now) {
                if abs(last.healthPercent - health) > 0.05 || last.cycleCount != cycles {
                    snapshots[snapshots.count - 1] = snap
                    changed = true
                }
            } else {
                snapshots.append(snap)
                changed = true
            }
        }

        if changed { save() }
    }

    func samples(since interval: TimeInterval) -> [LevelSample] {
        let cutoff = Date().addingTimeInterval(-interval)
        return samples.filter { $0.date >= cutoff }
    }

    func clear() {
        samples.removeAll()
        snapshots.removeAll()
        save()
    }

    func exportCSV() -> String {
        var lines = ["tarih,saglik_yuzde,dongu,azami_kapasite_mAh"]
        let f = ISO8601DateFormatter()
        for s in snapshots {
            lines.append("\(f.string(from: s.date)),\(String(format: "%.1f", s.healthPercent)),\(s.cycleCount),\(s.maxCapacity.map(String.init) ?? "")")
        }
        return lines.joined(separator: "\n")
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let stored = try? decoder.decode(Stored.self, from: data) {
            samples = stored.samples
            snapshots = stored.snapshots
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(Stored(samples: samples, snapshots: snapshots)) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
