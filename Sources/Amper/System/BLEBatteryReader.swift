import CoreBluetooth
import Foundation

/// Bağlı Bluetooth LE cihazlarının standart Pil Servisini (0x180F / 0x2A19) okur.
///
/// iPhone, Mac'e bağlıyken bu servisi yayınlar; HID-over-GATT kullanan fare ve
/// klavyeler (ör. Logitech MX serisi) de bu servisi zorunlu olarak sunar.
@MainActor
final class BLEBatteryReader: NSObject {
    /// Cihaz adı → pil yüzdesi
    private(set) var levels: [String: Int] = [:]
    /// Cihaz adı → model (ör. "iPhone16,1"), Device Information servisinden
    private(set) var models: [String: String] = [:]
    var onChange: (() -> Void)?

    private static let batteryService = CBUUID(string: "180F")
    private static let batteryLevel = CBUUID(string: "2A19")
    private static let infoService = CBUUID(string: "180A")
    private static let modelNumber = CBUUID(string: "2A24")

    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var characteristics: [UUID: CBCharacteristic] = [:]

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

        let connected = central.retrieveConnectedPeripherals(withServices: [Self.batteryService])
        let ids = Set(connected.map(\.identifier))

        // Artık bağlı olmayanları unut.
        for (id, p) in peripherals where !ids.contains(id) {
            peripherals[id] = nil
            characteristics[id] = nil
            if let name = p.name { levels[name] = nil; models[name] = nil }
        }

        for p in connected {
            if peripherals[p.identifier] == nil {
                peripherals[p.identifier] = p
                p.delegate = self
            }
            if let c = characteristics[p.identifier], p.state == .connected {
                p.readValue(for: c)
            } else if p.state == .connected {
                p.discoverServices([Self.batteryService, Self.infoService])
            } else {
                central.connect(p)
            }
        }
        onChange?()
    }

    private func store(_ level: Int, for peripheral: CBPeripheral) {
        guard let name = peripheral.name, (0...100).contains(level) else { return }
        if levels[name] != level {
            levels[name] = level
            onChange?()
        }
    }
}

extension BLEBatteryReader: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            if central.state == .poweredOn { refresh() }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated {
            peripheral.delegate = self
            peripheral.discoverServices([Self.batteryService, Self.infoService])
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
                store(Int(byte), for: peripheral)
            } else if characteristic.uuid == Self.modelNumber, let name = peripheral.name,
                      let model = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .controlCharacters) {
                models[name] = model
                onChange?()
            }
        }
    }
}
