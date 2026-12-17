import SwiftUI

/// Menü çubuğu ikonuna tıklayınca açılan panel.
struct PopoverView: View {
    let monitor: BatteryMonitor
    let history: HistoryStore
    var openSettings: () -> Void
    var quit: () -> Void

    @State private var range: TimeRange = .day

    enum TimeRange: String, CaseIterable, Identifiable {
        case hours3 = "3 sa", day = "24 sa", week = "7 gün"
        var id: String { rawValue }
        var seconds: TimeInterval {
            switch self {
            case .hours3: 3 * 3600
            case .day: 24 * 3600
            case .week: 7 * 24 * 3600
            }
        }
    }

    var body: some View {
        let info = monitor.info
        VStack(alignment: .leading, spacing: 16) {
            header(info)

            if info.hasBattery {
                Card(title: "Şu an") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        if let p = info.power {
                            StatTile(symbol: p > 0.05 ? "arrow.down.circle" : p < -0.05 ? "arrow.up.circle" : "pause.circle",
                                     title: p > 0.05 ? "Pile giren" : p < -0.05 ? "Tüketim" : "Pil boşta",
                                     value: Format.watts(p))
                        }
                        StatTile(symbol: "powerplug", title: "Adaptör",
                                 value: info.adapterWatts.map { "\($0) W" } ?? (info.isPluggedIn ? "Bağlı" : "Takılı değil"))
                        if let t = info.temperature {
                            StatTile(symbol: "thermometer.medium", title: "Sıcaklık",
                                     value: String(format: "%.1f °C", t),
                                     tint: t >= 40 ? .orange : .secondary)
                        }
                        if let v = info.voltage {
                            StatTile(symbol: "bolt", title: "Voltaj", value: String(format: "%.2f V", v))
                        }
                    }
                }

                Card(title: "Pil sağlığı") {
                    HealthSummary(info: info)
                }

                Card(title: "Şarj geçmişi") {
                    Picker("", selection: $range) {
                        ForEach(TimeRange.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    LevelChart(samples: history.samples(since: range.seconds))
                }
            }

            Divider()
            HStack {
                Button {
                    openSettings()
                } label: {
                    Label("Ayarlar…", systemImage: "gearshape")
                }
                Spacer()
                Button("Çıkış", role: .destructive) { quit() }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
        }
        .padding(16)
        .frame(width: 330)
    }

    private func header(_ info: BatteryInfo) -> some View {
        HStack(spacing: 14) {
            BigBatteryView(info: info)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(info.level)%")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(info.statusText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if info.lowPowerMode {
                    Label("Düşük Güç Modu açık", systemImage: "leaf.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                }
            }
        }
    }
}

struct HealthSummary: View {
    let info: BatteryInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(info.healthPercent.map { String(format: "%.1f%%", $0) } ?? "—")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                Text("azami kapasite")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(info.conditionText)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(conditionColor.opacity(0.2), in: Capsule())
                    .foregroundStyle(conditionColor)
            }
            if let h = info.healthPercent {
                ProgressView(value: h, total: 100)
                    .tint(conditionColor)
            }
            HStack {
                if let c = info.cycleCount {
                    Label("\(c)\(info.designCycleCount.map { " / \($0)" } ?? "") döngü", systemImage: "arrow.triangle.2.circlepath")
                }
                Spacer()
                if let m = info.maxCapacity, let d = info.designCapacity {
                    Text("\(m) / \(d) mAh")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }

    private var conditionColor: Color {
        switch info.conditionText {
        case "Normal": .green
        case "Bilinmiyor": .secondary
        case "Servis Önerilir": .orange
        default: .red
        }
    }
}
