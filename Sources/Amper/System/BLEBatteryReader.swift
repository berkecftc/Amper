import CoreBluetooth
import Foundation

/// Bluetooth LE cihazlarının standart Pil Servisini (0x180F / 0x2A19) okur.
///
/// iPhone, Mac'e bağlıyken bu servisi yayınlar; HID-over-GATT kullanan fare ve
/// klavyeler (ör. Logitech MX serisi) de bu servisi zorunlu olarak sunar.
///
/// iPhone, macOS'un Bluetooth bağlantısını sık sık açıp kapatır. Bu yüzden pili bir kez
/// okunan cihazlar hatırlanır: kimliklerine bekleyen (zaman aşımı olmayan) bir bağlantı
/// isteği bırakılır, cihaz menzile girince otomatik bağlanıp yeniden okunur. Bağlı
/// değilken son bilinen değer saklanır.
@MainActor
final class BLEBatteryReader: NSObject {
    struct Reading: Codable, Equatable {
        var id: UUID
        var name: String
        var level: Int
        var model: String?
        var updated: Date
    }

    /// Cihaz adı → son okuma (kalıcı)
    private(set) var readings: [String: Reading] = [:]
    /// Şu anda bağlı olan cihaz adları
    private(set) var live: Set<String> = []
    var onChange: (() -> Void)?

    private static let batteryService = CBUUID(string: "180F")
    private static let batteryLevel = CBUUID(string: "2A19")
    private static let infoService = CBUUID(string: "180A")
    private static let modelNumber = CBUUID(string: "2A24")
    private static let storageKey = "bleReadings"
    /// Bu kadar süredir görülmeyen cihazlar unutulur.
    private static let forgetAfter: TimeInterval = 7 * 24 * 3600

    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var characteristics: [UUID: CBCharacteristic] = [:]
    /// Bağlantı sırasında henüz adı bilinmeyen cihazlar için kimlik → ad
    private var names: [UUID: String] = [:]
    /// Pil seviyesinden önce gelen model bilgileri
    private var pendingModels: [UUID: String] = [:]

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([String: Reading].self, from: data) {
            readings = saved.filter { Date().timeIntervalSince($0.value.updated) < Self.forgetAfter }
            for r in readings.values { names[r.id] = r.name }
        }
    }

    /// Bluetooth izni istenmeden önce çağrılmamalı; ilk çağrı izni tetikler.
    func start() {
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main)
        } else {
            refresh()
        }
    }

    func refresh() {
        guard let central, central.state == .poweredOn else { return }

        // 1) Sistemin şu anda bağlı tuttuğu pil servisli cihazlar
        var candidates = central.retrieveConnectedPeripherals(withServices: [Self.batteryService])
        // 2) Daha önce pilini okuduğumuz cihazlar (bağlı olmasalar da)
        let knownIDs = readings.values.map(\.id).filter { id in !candidates.contains { $0.identifier == id } }
        candidates += central.retrievePeripherals(withIdentifiers: knownIDs)

        for p in candidates {
            if peripherals[p.identifier] == nil {
                peripherals[p.identifier] = p
                p.delegate = self
            }
            switch p.state {
            case .connected:
                if let c = characteristics[p.identifier] {
                    p.readValue(for: c)
                } else {
                    p.discoverServices([Self.batteryService, Self.infoService])
                }
            case .disconnected:
                connect(p)
            default:
                break // bağlanıyor; menzile girince didConnect gelir
            }
        }
        updateLive()
    }

    private func connect(_ p: CBPeripheral) {
        // Bekleyen bağlantı isteği zaman aşımına uğramaz; cihaz menzile girince tamamlanır.
        central?.connect(p, options: [CBConnectPeripheralOptionEnableAutoReconnect: true])
    }

    private func updateLive() {
        let now = Set(peripherals.values.filter { $0.state == .connected }.compactMap(name(of:)))
        if now != live {
            live = now
            onChange?()
        }
    }

    private func name(of p: CBPeripheral) -> String? {
        p.name ?? names[p.identifier]
    }

    private func store(level: Int? = nil, model: String? = nil, for p: CBPeripheral) {
        guard let name = name(of: p) else { return }
        names[p.identifier] = name
        var r = readings[name] ?? Reading(id: p.identifier, name: name, level: -1,
                                          model: pendingModels[p.identifier], updated: Date())
        r.id = p.identifier
        if model != nil && r.level < 0 { pendingModels[p.identifier] = model }
        if let level, (0...100).contains(level) { r.level = level; r.updated = Date() }
        if let model { r.model = model }
        guard r.level >= 0, r != readings[name] else { return }
        readings[name] = r
        if let data = try? JSONEncoder().encode(readings) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
        onChange?()
    }
}

extension BLEBatteryReader: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            if central.state == .poweredOn { refresh() } else { updateLive() }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated {
            peripheral.delegate = self
            peripheral.discoverServices([Self.batteryService, Self.infoService])
            updateLive()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                                    timestamp: CFAbsoluteTime, isReconnecting: Bool, error: Error?) {
        MainActor.assumeIsolated {
            characteristics[peripheral.identifier] = nil
            if !isReconnecting { connect(peripheral) }
            updateLive()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            // Biraz sonra yeniden dene; cihaz menzil dışında olabilir.
            DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
                guard let self, peripheral.state == .disconnected else { return }
                self.connect(peripheral)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            for service in peripheral.services ?? [] {
                if service.uuid == Self.batteryService {
                    peripheral.discoverCharacteristics([Self.batteryLevel], for: service)
                } else if service.uuid == Self.infoService {
                    peripheral.discoverCharacteristics([Self.modelNumber], for: service)
                }
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        MainActor.assumeIsolated {
            for c in service.characteristics ?? [] {
                if c.uuid == Self.batteryLevel {
                    characteristics[peripheral.identifier] = c
                    peripheral.readValue(for: c)
                    if c.properties.contains(.notify) { peripheral.setNotifyValue(true, for: c) }
                } else if c.uuid == Self.modelNumber {
                    peripheral.readValue(for: c)
                }
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            guard error == nil, let data = characteristic.value else { return }
            if characteristic.uuid == Self.batteryLevel, let byte = data.first {
                store(level: Int(byte), for: peripheral)
            } else if characteristic.uuid == Self.modelNumber,
                      let model = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .controlCharacters) {
                store(model: model, for: peripheral)
            }
            updateLive()
        }
    }

    nonisolated func peripheralDidUpdateName(_ peripheral: CBPeripheral) {
        MainActor.assumeIsolated { updateLive() }
    }
}
