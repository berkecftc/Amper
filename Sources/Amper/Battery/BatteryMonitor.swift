import Foundation
import IOKit
import IOKit.ps

/// IOKit üzerinden pil bilgisini okur ve değişiklikleri bildirir.
@MainActor
@Observable
final class BatteryMonitor {
    private(set) var info = BatteryInfo()

    /// Her yenilemede çağrılır (değişiklik olmasa da), alarm ve geçmiş için.
    @ObservationIgnored var onUpdate: ((BatteryInfo) -> Void)?

    @ObservationIgnored private var runLoopSource: CFRunLoopSource?
    @ObservationIgnored private var timer: Timer?

    func start() {
        refresh()

        // Güç kaynağı değiştiğinde (seviye, adaptör, vb.) IOKit bize haber verir.
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.refresh() }
        }, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
            runLoopSource = source
        }

        // Sıcaklık, akım gibi değerler bildirim olmadan da değişir.
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }

        NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh() {
        let new = Self.read()
        if new != info { info = new }
        onUpdate?(new)
    }

    // MARK: - Okuma

    static func read() -> BatteryInfo {
        var info = BatteryInfo()
        info.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

        // 1) Power Sources API: seviye, şarj durumu, kalan süre
        let blob = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let list = IOPSCopyPowerSourcesList(blob).takeRetainedValue() as [CFTypeRef]
        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  desc[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }

            info.hasBattery = true
            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
            let max = desc[kIOPSMaxCapacityKey] as? Int ?? 100
            info.level = max > 0 ? Int((Double(current) / Double(max) * 100).rounded()) : current
            info.isCharging = desc[kIOPSIsChargingKey] as? Bool ?? false
            info.isPluggedIn = (desc[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            info.isCharged = desc[kIOPSIsChargedKey] as? Bool ?? false
            if let t = desc[kIOPSTimeToEmptyKey] as? Int, t > 0, !info.isPluggedIn { info.timeToEmpty = t }
            if let t = desc[kIOPSTimeToFullChargeKey] as? Int, t > 0, info.isCharging { info.timeToFull = t }
            info.condition = desc[kIOPSBatteryHealthKey] as? String
        }

        if let adapter = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any] {
            info.adapterWatts = adapter[kIOPSPowerAdapterWattsKey] as? Int
            info.adapterName = adapter["Name"] as? String
        }

        // 2) AppleSmartBattery: döngü, kapasite, sıcaklık, voltaj, akım
        let reg = registryProperties()
        guard !reg.isEmpty else { return info }
        let batteryData = reg["BatteryData"] as? [String: Any] ?? [:]

        func number(_ key: String) -> Int? {
            guard let n = (reg[key] ?? batteryData[key]) as? NSNumber else { return nil }
            var v = n.int64Value
            // Bazı değerler 32 bit işaretsiz olarak gelir; işaretli değere çevir.
            if v > Int64(Int32.max), v <= Int64(UInt32.max) { v = Int64(Int32(truncatingIfNeeded: v)) }
            return Int(v)
        }

        info.cycleCount = number("CycleCount")
        info.designCycleCount = number("DesignCycleCount9C") ?? number("DesignCycleCount")
        info.designCapacity = number("DesignCapacity")
        info.maxCapacity = number("NominalChargeCapacity") ?? number("AppleRawMaxCapacity")
        info.currentCapacity = number("AppleRawCurrentCapacity")
        if let t = number("Temperature") ?? number("VirtualTemperature"), t != 0 { info.temperature = Double(t) / 100 }
        if let v = number("Voltage") { info.voltage = Double(v) / 1000 }
        if let a = number("Amperage") ?? number("InstantAmperage") { info.amperage = Double(a) / 1000 }
        if let charger = reg["ChargerData"] as? [String: Any], let r = charger["NotChargingReason"] as? NSNumber {
            info.notChargingReason = r.intValue
        }
        info.serial = (reg["Serial"] ?? reg["BatterySerialNumber"]) as? String

        if !info.hasBattery, (reg["BatteryInstalled"] as? Bool) == true { info.hasBattery = true }
        return info
    }

    private static func registryProperties() -> [String: Any] {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return [:] }
        defer { IOObjectRelease(service) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any]
        else { return [:] }
        return dict
    }
}
