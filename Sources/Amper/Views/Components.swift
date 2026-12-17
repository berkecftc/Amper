import SwiftUI
import Charts

/// Pil sağlığı özeti: yüzde, durum etiketi, çubuk, döngü ve kapasite.
struct HealthSummary: View {
    let info: BatteryInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(info.healthPercent.map { String(format: "%%%.1f", $0) } ?? "—")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                Text("azami kapasite")
                    .foregroundStyle(.secondary)
                Spacer()
                Chip(text: info.conditionText, tint: conditionColor)
            }
            if let h = info.healthPercent {
                Capsule().fill(Color.primary.opacity(0.08)).frame(height: 6)
                    .overlay(alignment: .leading) {
                        GeometryReader { g in
                            Capsule().fill(conditionColor.gradient).frame(width: g.size.width * h / 100)
                        }
                    }
            }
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

/// Şarj seviyesi geçmişi grafiği.
struct LevelChart: View {
    let samples: [LevelSample]
    var height: CGFloat = 90

    var body: some View {
        if samples.count < 2 {
            Text("Grafik için veri toplanıyor…")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: height)
        } else {
            Chart(samples) { s in
                AreaMark(x: .value("Zaman", s.date), y: .value("Seviye", s.level))
                    .foregroundStyle(LinearGradient(colors: [.green.opacity(0.35), .green.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Zaman", s.date), y: .value("Seviye", s.level))
                    .foregroundStyle(.green)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.monotone)
            }
            .chartYScale(domain: 0...100)
            .chartYAxis {
                AxisMarks(values: [0, 50, 100]) { v in
                    AxisGridLine()
                    AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%") }
                }
            }
            .frame(height: height)
        }
    }
}

/// Pil sağlığı (azami kapasite) geçmişi.
struct HealthChart: View {
    let snapshots: [HealthSnapshot]

    var body: some View {
        if snapshots.count < 2 {
            Text("Sağlık geçmişi her gün otomatik kaydedilir. Grafik birkaç gün sonra burada görünecek.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 140)
                .multilineTextAlignment(.center)
        } else {
            let minValue = max(0, (snapshots.map(\.healthPercent).min() ?? 80) - 5)
            Chart(snapshots) { s in
                LineMark(x: .value("Tarih", s.date), y: .value("Sağlık", s.healthPercent))
                    .foregroundStyle(.green)
                    .symbol(.circle)
            }
            .chartYScale(domain: minValue...100)
            .frame(height: 160)
        }
    }
}
