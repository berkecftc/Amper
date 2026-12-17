import Foundation

/// macOS'un yerleşik Şarj Limitini (Sistem Ayarları → Pil → Şarj) yönetir.
///
/// Sistem Ayarları'nın kullandığı `PowerUI.framework` içindeki `PowerUISmartChargeClient`
/// sınıfına çalışma zamanında erişir (özel API). Şarj donanım tarafından durdurulur,
/// bu yüzden limit uykuda ve Amper kapalıyken de geçerlidir; root yetkisi gerekmez.
@MainActor
@Observable
final class ChargeLimitController {
    enum State: Equatable {
        case unknown, off, on, temporarilyOff
    }

    private(set) var isSupported = false
    private(set) var state: State = .unknown
    private(set) var limit = 80
    private(set) var availableLimits: [Int] = [80, 85, 90, 95, 100]
    private(set) var lastError: String?

    var isEnabled: Bool { state == .on || state == .temporarilyOff }
    var isChargingToFull: Bool { state == .temporarilyOff }

    @ObservationIgnored private let client = PowerUIClient()

    init() {
        refresh()
    }

    func refresh() {
        guard let client else {
            isSupported = false
            lastError = "Bu macOS sürümünde şarj limiti arayüzü bulunamadı."
            return
        }
        isSupported = client.isSupported
        guard isSupported else { return }
        let raw = client.state
        state = switch raw {
        case 0: .off
        case 1: .on
        case nil: .unknown
        default: .temporarilyOff // 3: geçici olarak %100'e şarj
        }
        if state != .temporarilyOff, let l = client.limit, l > 0 { limit = l }
        if let list = client.availableLimits, !list.isEmpty { availableLimits = list }
    }

    func setEnabled(_ on: Bool) {
        run(on ? "etkinleştirilemedi" : "kapatılamadı") { on ? $0.enable() : $0.disable() }
    }

    func setLimit(_ value: Int) {
        let snapped = availableLimits.min { abs($0 - value) < abs($1 - value) } ?? value
        run("ayarlanamadı") { client in
            client.setLimit(snapped) && (self.isEnabled || client.enable())
        }
    }

    /// "Bir kereliğine %100'e şarj et": limiti geçici olarak askıya alır.
    func chargeToFullOnce(_ on: Bool) {
        run(on ? "askıya alınamadı" : "geri açılamadı") { on ? $0.temporarilyDisable() : $0.enable() }
    }

    /// Pil dolunca geçici askıyı kaldırıp limiti geri açar.
    func handle(_ info: BatteryInfo) {
        if state == .temporarilyOff, info.level >= 100 || info.isCharged {
            chargeToFullOnce(false)
        }
    }

    private func run(_ failure: String, _ action: (PowerUIClient) -> Bool) {
        guard let client else { return }
        lastError = action(client) ? nil : "Şarj limiti \(failure)."
        refresh()
    }
}

/// `PowerUISmartChargeClient` için ince bir sarmalayıcı. Metot imzaları
/// macOS 26/27'de doğrulandı; bir metot yoksa çağrı güvenle başarısız olur.
private final class PowerUIClient {
    private let object: NSObject

    init?() {
        guard dlopen("/System/Library/PrivateFrameworks/PowerUI.framework/PowerUI", RTLD_NOW) != nil,
              let cls = NSClassFromString("PowerUISmartChargeClient") as? NSObject.Type,
              let allocated = cls.perform(NSSelectorFromString("alloc"))?.takeUnretainedValue() as? NSObject,
              allocated.responds(to: NSSelectorFromString("initWithClientName:")),
              let client = allocated.perform(NSSelectorFromString("initWithClientName:"), with: "Amper")?
                .takeUnretainedValue() as? NSObject
        else { return nil }
        object = client
    }

    private typealias BoolNoArg = @convention(c) (NSObject, Selector) -> Bool
    private typealias BoolErr = @convention(c) (NSObject, Selector, AutoreleasingUnsafeMutablePointer<NSError?>?) -> Bool
    private typealias U64Err = @convention(c) (NSObject, Selector, AutoreleasingUnsafeMutablePointer<NSError?>?) -> UInt64
    private typealias U8Err = @convention(c) (NSObject, Selector, AutoreleasingUnsafeMutablePointer<NSError?>?) -> UInt8
    private typealias ObjErr = @convention(c) (NSObject, Selector, AutoreleasingUnsafeMutablePointer<NSError?>?) -> AnyObject?
    private typealias SetU8Err = @convention(c) (NSObject, Selector, UInt8, AutoreleasingUnsafeMutablePointer<NSError?>?) -> Bool

    private func imp<T>(_ name: String, as type: T.Type) -> (T, Selector)? {
        let sel = NSSelectorFromString(name)
        guard object.responds(to: sel) else { return nil }
        return (unsafeBitCast(object.method(for: sel), to: type), sel)
    }

    var isSupported: Bool {
        guard let (f, sel) = imp("isMCLSupported", as: BoolNoArg.self) else { return false }
        return f(object, sel)
    }

    /// 0 = kapalı, 1 = açık, 3 = geçici olarak askıda (%100'e şarj)
    var state: UInt64? {
        guard let (f, sel) = imp("isMCLCurrentlyEnabled:", as: U64Err.self) else { return nil }
        var error: NSError?
        let value = f(object, sel, &error)
        return error == nil ? value : nil
    }

    var limit: Int? {
        guard let (f, sel) = imp("getMCLLimitWithError:", as: U8Err.self) else { return nil }
        var error: NSError?
        let value = f(object, sel, &error)
        return error == nil ? Int(value) : nil
    }

    var availableLimits: [Int]? {
        guard let (f, sel) = imp("availableChargeLimitsWithError:", as: ObjErr.self) else { return nil }
        var error: NSError?
        return (f(object, sel, &error) as? [NSNumber])?.map(\.intValue).sorted()
    }

    func setLimit(_ value: Int) -> Bool {
        guard let (f, sel) = imp("setMCLLimit:error:", as: SetU8Err.self) else { return false }
        var error: NSError?
        return f(object, sel, UInt8(clamping: value), &error)
    }

    func enable() -> Bool { call("enableMCL:") }
    func disable() -> Bool { call("disableMCL:") }
    func temporarilyDisable() -> Bool { call("temporarilyDisableMCL:") }

    private func call(_ name: String) -> Bool {
        guard let (f, sel) = imp(name, as: BoolErr.self) else { return false }
        var error: NSError?
        return f(object, sel, &error)
    }
}
