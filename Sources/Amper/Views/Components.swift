import SwiftUI
import Charts

extension BatteryInfo {
    var accent: Color {
        if isCharging || isPluggedIn { return .green }
        if level <= 10 { return .red }
        if level <= 20 { return .orange }
        return .green
    }
}

/// Büyük, yatay pil göstergesi.
struct BigBatteryView: View {
    let info: BatteryInfo

    var body: some View {
        HStack(spacing: 3) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(.secondary.opacity(0.5), lineWidth: 2)
                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(info.accent.gradient)
                        .frame(width: max(6, (geo.size.width) * CGFloat(info.level) / 100))
                }
                .padding(5)
                if info.isCharging || info.isPluggedIn {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(width: 92, height: 42)
            RoundedRectangle(cornerRadius: 2)
                .fill(.secondary.opacity(0.5))
                .frame(width: 4, height: 14)
        }
        .animation(.easeInOut, value: info.level)
    }
}

struct StatTile: View {
    let symbol: String
    let title: String
    let value: String
    var tint: Color = .secondary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(tint)
            Text(value)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            content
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
