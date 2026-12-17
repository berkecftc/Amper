import AppKit

struct EnergyApp: Identifiable {
    let id: String
    let name: String
    let impact: Double
    let icon: NSImage?
}

/// `top` ile süreçlerin enerji etkisini ölçer ve uygulama bazında toplar.
@MainActor
@Observable
final class EnergyMonitor {
    private(set) var apps: [EnergyApp] = []
    private(set) var isLoading = false
    private(set) var lastUpdate: Date?

    /// Bu değerin altındaki uygulamalar "yoğun" sayılmaz.
    var minimumImpact: Double = 1.0

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        Task.detached(priority: .utility) {
            // İlk örnek anlık değildir; ikinci örnek 1 sn'lik gerçek ölçümdür.
            let output = Shell.run("/usr/bin/top", ["-l", "2", "-s", "1", "-o", "power",
                                                   "-stats", "pid,command,power", "-n", "25"]).output
            let processes = Self.parse(output)
            await MainActor.run { self.apply(processes) }
        }
    }

    nonisolated static func parse(_ output: String) -> [(pid: pid_t, command: String, power: Double)] {
        let lines = output.components(separatedBy: "\n")
        guard let header = lines.lastIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("PID") }) else { return [] }
        var result: [(pid_t, String, Double)] = []
        for line in lines[(header + 1)...] {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count >= 3, let pid = pid_t(parts[0]), let power = Double(parts[parts.count - 1]) else { continue }
            let command = parts[1..<(parts.count - 1)].joined(separator: " ")
            result.append((pid, command, power))
        }
        return result
    }

    private func apply(_ processes: [(pid: pid_t, command: String, power: Double)]) {
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        var totals: [String: (app: NSRunningApplication, impact: Double)] = [:]

        for p in processes where p.power > 0 {
            // Doğrudan uygulama mı, yoksa bir uygulamanın yardımcı süreci mi ("Google Chrome He…")?
            let app = running.first { $0.processIdentifier == p.pid }
                ?? running.first { app in
                    guard let name = app.localizedName, name.count >= 4 else { return false }
                    return p.command.hasPrefix(name) || name.hasPrefix(p.command)
                }
            guard let app, let key = app.bundleIdentifier ?? app.localizedName else { continue }
            totals[key, default: (app, 0)].impact += p.power
        }

        apps = totals
            .filter { $0.value.impact >= minimumImpact }
            .sorted { $0.value.impact > $1.value.impact }
            .prefix(6)
            .map { key, value in
                EnergyApp(id: key, name: value.app.localizedName ?? key, impact: value.impact, icon: value.app.icon)
            }
        lastUpdate = Date()
        isLoading = false
    }
}
