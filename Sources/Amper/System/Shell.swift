import AppKit

enum Shell {
    /// Bir komutu çalıştırır, çıktısını ve çıkış kodunu döndürür. Ana iş parçacığında çağırmayın.
    @discardableResult
    static func run(_ path: String, _ args: [String]) -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return (-1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}

/// macOS güç ayarlarıyla ilgili kısayollar.
enum PowerControl {
    static func openBatterySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!)
    }

    /// Düşük Güç Modu yönetici yetkisi ister; macOS parola penceresini kendisi gösterir.
    static func setLowPowerMode(_ on: Bool, completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        let script = "do shell script \"/usr/bin/pmset -a lowpowermode \(on ? 1 : 0)\" with administrator privileges"
        Task.detached(priority: .userInitiated) {
            let result = Shell.run("/usr/bin/osascript", ["-e", script])
            await completion(result.status == 0)
        }
    }
}
