import Foundation
import IOBluetooth

/// macOS bir Bluetooth cihazına (ör. iPhone) bağlandığında haber verir.
///
/// iPhone yalnızca kısa aralıklarla bağlı kalır; bu bildirim sayesinde pil
/// seviyesi o anda okunur ve kimliği hatırlanır.
@MainActor
final class BluetoothConnectWatcher: NSObject {
    var onConnect: (() -> Void)?
    private var notification: IOBluetoothUserNotification?

    func start() {
        guard notification == nil else { return }
        notification = IOBluetoothDevice.register(forConnectNotifications: self,
                                                  selector: #selector(deviceConnected(_:device:)))
    }

    @objc private func deviceConnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        // Bağlantının GATT tarafı birkaç saniye içinde hazır olur.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.onConnect?()
        }
    }
}
