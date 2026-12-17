import Foundation

struct ConnectedDevice: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let symbol: String
    /// Cihaz pil bilgisini paylaşmıyorsa nil.
    let level: Int?
    /// Ör. AirPods için "Sol %100 · Sağ %98 · Kutu %51"
    let detail: String?
}

/// Bluetooth cihazlarının (AirPods, Magic Mouse/Keyboard/Trackpad vb.) pil seviyelerini okur.
@MainActor
@Observable
final class DeviceMonitor {
    private(set) var devices: [ConnectedDevice] = []
    private(set) var isLoading = false
    private(set) var lastUpdate: Date?

    @ObservationIgnored var onUpdate: (([ConnectedDevice]) -> Void)?

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        Task.detached(priority: .utility) {
            let found = Self.readBluetooth() + Self.readHID()
            var seen = Set<String>()
            // Pil bilgisi olanlar önce gelsin; aynı ada sahip kayıtlardan bilgisi olanı tut.
            let sorted = found.sorted { ($0.level != nil ? 0 : 1) < ($1.level != nil ? 0 : 1) }
            let unique = sorted.filter { seen.insert($0.name).inserted }
            await MainActor.run {
                self.devices = unique
                self.isLoading = false
                self.lastUpdate = Date()
                self.onUpdate?(unique)
            }
        }
    }

    // MARK: - Okuma

    /// `system_profiler SPBluetoothDataType` — AirPods ve Apple aksesuarları.
    nonisolated private static func readBluetooth() -> [ConnectedDevice] {
        let output = Shell.run("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"]).output
        guard let data = output.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let controllers = root["SPBluetoothDataType"] as? [[String: Any]]
        else { return [] }

        var result: [ConnectedDevice] = []
        for controller in controllers {
            for entry in controller["device_connected"] as? [[String: Any]] ?? [] {
                for (name, value) in entry {
                    guard let props = value as? [String: Any] else { continue }
                    let main = percent(props["device_batteryLevelMain"]) ?? percent(props["device_batteryLevel"])
                    let left = percent(props["device_batteryLevelLeft"])
                    let right = percent(props["device_batteryLevelRight"])
                    let box = percent(props["device_batteryLevelCase"])
                    let buds = [left, right].compactMap { $0 }
                    let level = main ?? buds.min() ?? box

                    var parts: [String] = []
                    if let left { parts.append("Sol %\(left)") }
                    if let right { parts.append("Sağ %\(right)") }
                    if let box { parts.append("Kutu %\(box)") }
                    let minor = props["device_minorType"] as? String ?? ""
                    result.append(ConnectedDevice(name: name, symbol: symbol(name: name, type: minor),
                                                  level: level, detail: parts.count > 1 ? parts.joined(separator: " · ") : nil))
                }
            }
        }
        return result
    }

    /// IORegistry'de `BatteryPercent` yayınlayan HID cihazları (Magic Mouse/Keyboard/Trackpad).
    nonisolated private static func readHID() -> [ConnectedDevice] {
        let output = Shell.run("/usr/sbin/ioreg", ["-r", "-k", "BatteryPercent", "-a"]).output
        guard let data = output.data(using: .utf8), !data.isEmpty,
              let list = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]]
        else { return [] }
        return list.compactMap { item in
            guard let name = item["Product"] as? String, let level = item["BatteryPercent"] as? Int else { return nil }
            return ConnectedDevice(name: name, symbol: symbol(name: name, type: ""), level: level, detail: nil)
        }
    }

    nonisolated private static func percent(_ value: Any?) -> Int? {
        if let n = value as? Int { return n }
        guard let s = value as? String else { return nil }
        return Int(s.filter(\.isNumber))
    }

    nonisolated private static func symbol(name: String, type: String) -> String {
        let n = name.lowercased(), t = type.lowercased()
        if n.contains("airpods max") { return "airpodsmax" }
        if n.contains("airpods pro") { return "airpodspro" }
        if n.contains("airpods") { return "airpods" }
        if t.contains("mouse") || n.contains("mouse") { return "computermouse" }
        if t.contains("keyboard") || n.contains("keyboard") { return "keyboard" }
        if t.contains("trackpad") || n.contains("trackpad") { return "rectangle.and.hand.point.up.left" }
        if t.contains("headphone") || t.contains("headset") { return "headphones" }
        if t.contains("watch") || n.contains("watch") { return "applewatch" }
        if t.contains("phone") { return "iphone" }
        if t.contains("speaker") { return "hifispeaker" }
        if t.contains("gamepad") || t.contains("controller") { return "gamecontroller" }
        return "dot.radiowaves.left.and.right"
    }
}
