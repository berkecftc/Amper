import SwiftUI

/// Menü çubuğu ikonuna tıklayınca açılan kartlı panel.
struct PopoverView: View {
    let monitor: BatteryMonitor
    let history: HistoryStore
    let energy: EnergyMonitor
    let devices: DeviceMonitor
    @Bindable var settings: AppSettings
    @Bindable var alerts: AlertManager
    let chargeLimit: ChargeLimitController
    var openSettings: (SettingsPage?) -> Void
    var quit: () -> Void

    var body: some View {
        let info = monitor.info
        let accent = settings.accent.color(for: info, low: settings.lowLevel, critical: settings.criticalLevel)
        // Panel ekrandan uzun olursa macOS onu menü çubuğundan koparıp kaydırıyor ve üstünü kesiyor.
        // Bu yüzden yükseklik ekranla sınırlanır, fazlası panelin içinde kaydırılır.
        let maxHeight = max(320, (NSScreen.main?.visibleFrame.height ?? 800) - 40)

        ViewThatFits(in: .vertical) {
            panel(info: info, accent: accent)
            ScrollView(.vertical) {
                panel(info: info, accent: accent)
            }
            .scrollIndicators(.automatic)
            .frame(height: maxHeight)
        }
        .frame(width: 340)
        .frame(maxHeight: maxHeight)
        .tint(accent)
        .onChange(of: settings.energyExpanded) { _, open in if open { energy.refresh() } }
        .onChange(of: settings.devicesExpanded) { _, open in if open { devices.refresh() } }
    }

    private func panel(info: BatteryInfo, accent: Color) -> some View {
        VStack(spacing: 10) {
            HeroCard(info: info, accent: accent,
                     ticks: settings.showThresholdTicks ? alerts.levelTicks : [],
                     chargeLimit: chargeLimit,
                     openCharging: { openSettings(.charging) })

            if info.hasBattery && settings.showInfoSection {
                CollapsibleCard(title: "Pil Bilgileri", symbol: "info.circle.fill", tint: .blue,
                                isExpanded: $settings.infoExpanded) {
                    BatteryDetails(info: info)
                }
            }

            if settings.showEnergySection {
                CollapsibleCard(title: "Yoğun Enerji Kullanan Uygulamalar", symbol: "bolt.circle", tint: .primary,
                                isExpanded: $settings.energyExpanded) {
                    EnergyList(energy: energy)
                }
            }

            if settings.showDevicesSection {
                CollapsibleCard(title: "Bağlı Cihazlar", symbol: "platter.2.filled.iphone", tint: .primary,
                                isExpanded: $settings.devicesExpanded) {
                    DeviceList(devices: devices, accent: accent)
                }
            }

            if info.hasBattery && settings.showHistorySection {
                CollapsibleCard(title: "Şarj Geçmişi", symbol: "chart.xyaxis.line", tint: .primary,
                                isExpanded: $settings.historyExpanded) {
                    HistorySection(history: history)
                }
            }

            MenuCard(info: info, monitor: monitor, openSettings: { openSettings(nil) }, quit: quit)
        }
        .padding(10)
        .frame(width: 340)
    }
}

// MARK: - Kart stili

extension View {
    func card() -> some View {
        background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
    }
}

extension PanelAccent {
    func color(for info: BatteryInfo, low: Int, critical: Int) -> Color {
        switch self {
        case .automatic:
            if info.isCharging || info.isPluggedIn { return .green }
            if info.level <= critical { return .red }
            if info.level <= low { return .orange }
            if info.lowPowerMode { return .yellow }
            return .green
        case .green: return .green
        case .mint: return .mint
        case .blue: return .blue
        case .purple: return .purple
        case .pink: return .pink
        case .orange: return .orange
        }
    }
}

struct Chip: View {
    let text: String
    var tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

// MARK: - Üst kart

private struct HeroCard: View {
    let info: BatteryInfo
    let accent: Color
    let ticks: [Int]
    let chargeLimit: ChargeLimitController
    var openCharging: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(info.level)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .contentTransition(.numericText(value: Double(info.level)))
                        Text("%")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(accent)
                    .monospacedDigit()

                    Spacer()

                    VStack(alignment: .trailing, spacing: 3) {
                        Text(timeCaption)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(timeValue)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .padding(.top, 10)
                }

                HStack(spacing: 8) {
                    Image(systemName: statusSymbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(statusTitle)
                        .font(.system(size: 15, weight: .semibold))
                    if info.lowPowerMode {
                        Chip(text: "Düşük Güç", tint: .yellow)
                    }
                }

                ChargeBar(level: info.level, accent: accent, ticks: ticks)
            }
            .padding(16)

            if info.hasBattery {
                Divider()
                powerRow
                Divider().padding(.leading, 16)
                limitRow
            }
        }
        .card()
    }

    // Kalan süre
    private var timeCaption: String {
        if info.isCharging || info.isChargingPaused { return "TAM DOLMASINA" }
        if info.isPluggedIn { return "DURUM" }
        return "KALAN SÜRE"
    }

    private var timeValue: String {
        if !info.hasBattery { return "—" }
        if info.isCharging { return info.timeToFull.map(Format.duration) ?? "Hesaplanıyor" }
        if info.isChargingPaused { return "Duraklatıldı" }
        if info.isPluggedIn { return "Dolu" }
        return info.timeToEmpty.map(Format.duration) ?? "Hesaplanıyor"
    }

    private var statusTitle: String {
        if !info.hasBattery { return "Pil bulunamadı" }
        if info.isCharging { return "Şarj Oluyor" }
        if info.isChargingPaused { return "Şarj Duraklatıldı" }
        if info.isPluggedIn { return "Tamamen Şarjlı" }
        return "Pil Gücüyle Çalışıyor"
    }

    private var statusSymbol: String {
        if info.isCharging { return "bolt.fill" }
        if info.isChargingPaused { return "bolt.shield.fill" }
        if info.isPluggedIn { return "checkmark.seal.fill" }
        return "battery.75percent"
    }

    // Güç satırı
    @ViewBuilder private var powerRow: some View {
        if info.isChargingPaused {
            Button(action: openCharging) {
                row(symbol: "leaf.fill", tint: .green, title: "Duraklatıldı: Pil korunuyor") {
                    Chip(text: "%\(chargeLimit.isEnabled ? chargeLimit.limit : info.level)", tint: .green)
                    chevron
                }
            }
            .buttonStyle(.plain)
            .help("Şarj ayarlarını aç")
        } else if info.isPluggedIn {
            row(symbol: "powerplug.fill", tint: .secondary,
                title: info.adapterWatts.map { "\($0) W adaptör" } ?? "Adaptöre bağlı") {
                if let p = info.power, p > 0.05 {
                    Text("+\(Format.watts(p))").font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.green)
                }
            }
        } else {
            row(symbol: "arrow.down.right.circle", tint: .secondary, title: "Anlık tüketim") {
                if let p = info.power {
                    Text(Format.watts(p)).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                }
            }
        }
    }

    // Şarj limiti: kapalıyken açma kısayolu, açıkken "bir kere %100'e şarj et"
    @ViewBuilder private var limitRow: some View {
        if !chargeLimit.isSupported {
            Button(action: PowerControl.openBatterySettings) {
                row(symbol: "leaf", tint: .secondary, title: "Şarj limiti") {
                    Text("macOS ayarları").font(.system(size: 12)).foregroundStyle(.tertiary)
                    chevron
                }
            }
            .buttonStyle(.plain)
        } else if chargeLimit.isEnabled {
            row(symbol: "arrow.uturn.up.circle", tint: chargeLimit.isChargingToFull ? .blue : .secondary,
                title: "Bir kere %100'e şarj et") {
                Toggle("", isOn: Binding(get: { chargeLimit.isChargingToFull },
                                         set: { chargeLimit.chargeToFullOnce($0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .help("Limit geçici olarak askıya alınır; pil dolunca kendiliğinden geri açılır")
        } else {
            row(symbol: "leaf", tint: .secondary, title: "Şarj limiti") {
                Menu {
                    ForEach(chargeLimit.availableLimits, id: \.self) { value in
                        Button("%\(value)") { chargeLimit.setLimit(value) }
                    }
                } label: {
                    Chip(text: "%\(chargeLimit.limit)", tint: .secondary)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .fixedSize()
                Toggle("", isOn: Binding(get: { chargeLimit.isEnabled }, set: { chargeLimit.setEnabled($0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .help("Şarjı seçilen seviyede durdurur (macOS Şarj Limiti)")
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.tertiary)
    }

    private func row<Trailing: View>(symbol: String, tint: Color, title: String,
                                     @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(tint)
                .frame(width: 22)
            Text(title)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer(minLength: 6)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// Eşik çizgili, parlayan şarj çubuğu.
struct ChargeBar: View {
    let level: Int
    let accent: Color
    let ticks: [Int]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let x = w * CGFloat(max(0, min(100, level))) / 100
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.09)).frame(height: 10)
                Capsule()
                    .fill(LinearGradient(colors: [accent.opacity(0.7), accent], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(10, x), height: 10)
                    .shadow(color: accent.opacity(0.55), radius: 6)
                ForEach(ticks.filter { $0 > 0 && $0 < 100 }, id: \.self) { t in
                    Rectangle()
                        .fill(Color.primary.opacity(t <= level ? 0.0 : 0.22))
                        .overlay(Rectangle().fill(Color.white.opacity(t <= level ? 0.45 : 0)))
                        .frame(width: 1.5, height: 10)
                        .offset(x: w * CGFloat(t) / 100 - 0.75)
                }
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(accent)
                    .brightness(0.15)
                    .frame(width: 3.5, height: 18)
                    .shadow(color: accent, radius: 4)
                    .offset(x: min(w - 3.5, max(0, x - 1.75)))
            }
            .frame(height: 18)
        }
        .frame(height: 18)
        .animation(.easeInOut(duration: 0.4), value: level)
    }
}

// MARK: - Açılır kart

struct CollapsibleCard<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    @Binding var isExpanded: Bool
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: symbol)
                        .font(.system(size: 16))
                        .foregroundStyle(tint)
                        .frame(width: 22)
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()
                content
                    .padding(16)
                    .transition(.opacity)
            }
        }
        .card()
    }
}

// MARK: - Bölümler

private struct BatteryDetails: View {
    let info: BatteryInfo

    var body: some View {
        VStack(spacing: 12) {
            HealthSummary(info: info)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
                if let c = info.cycleCount {
                    row("Döngü sayısı", info.designCycleCount.map { "\(c) / \($0)" } ?? "\(c)")
                }
                if let m = info.maxCapacity, let d = info.designCapacity {
                    row("Kapasite", "\(m) / \(d) mAh")
                }
                if let cur = info.currentCapacity { row("Anlık şarj", "\(cur) mAh") }
                if let t = info.temperature { row("Sıcaklık", String(format: "%.1f °C", t)) }
                if let v = info.voltage { row("Voltaj", String(format: "%.2f V", v)) }
                if let a = info.amperage { row("Akım", String(format: "%.2f A", a)) }
                if let p = info.power { row(p >= 0 ? "Pile giren güç" : "Tüketim", Format.watts(p)) }
                if let w = info.adapterWatts { row("Adaptör", "\(w) W" + (info.adapterName.map { " · \($0)" } ?? "")) }
            }
            .font(.system(size: 12.5))
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

struct EnergyList: View {
    let energy: EnergyMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if energy.apps.isEmpty {
                HStack(spacing: 8) {
                    if energy.isLoading { ProgressView().controlSize(.small) }
                    Text(energy.isLoading ? "Ölçülüyor…" : "Yoğun enerji kullanan uygulama yok")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                let maxImpact = max(energy.apps.map(\.impact).max() ?? 1, 1)
                ForEach(energy.apps) { app in
                    HStack(spacing: 10) {
                        if let icon = app.icon {
                            Image(nsImage: icon).resizable().frame(width: 22, height: 22)
                        } else {
                            Image(systemName: "app").frame(width: 22, height: 22)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(app.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                Spacer()
                                Text(String(format: "%.1f", app.impact))
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Capsule().fill(Color.primary.opacity(0.08)).frame(height: 4)
                                .overlay(alignment: .leading) {
                                    GeometryReader { g in
                                        Capsule().fill(app.impact > 20 ? Color.orange : Color.yellow)
                                            .frame(width: g.size.width * min(1, app.impact / maxImpact))
                                    }
                                }
                        }
                    }
                }
                Text("Değerler macOS enerji etkisi puanıdır.")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct DeviceList: View {
    let devices: DeviceMonitor
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if devices.devices.isEmpty {
                HStack(spacing: 8) {
                    if devices.isLoading { ProgressView().controlSize(.small) }
                    Text(devices.isLoading ? "Cihazlar aranıyor…" : "Bağlı Bluetooth cihazı yok")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(devices.devices) { device in
                    let level = device.level ?? 0
                    let color: Color = level <= 20 ? .red : level <= 40 ? .orange : accent
                    HStack(spacing: 12) {
                        Image(systemName: device.symbol)
                            .font(.system(size: 20, weight: .light))
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(device.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                Spacer()
                                if device.level != nil {
                                    Text("%\(level)")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(color)
                                } else {
                                    Text("pil bilgisi yok")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            if device.level != nil {
                                Capsule().fill(Color.primary.opacity(0.08)).frame(height: 4)
                                    .overlay(alignment: .leading) {
                                        GeometryReader { g in
                                            Capsule().fill(color).frame(width: g.size.width * CGFloat(level) / 100)
                                        }
                                    }
                            }
                            if let detail = device.detail {
                                Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                            if let seen = device.lastSeen {
                                Text("Bağlı değil · son değer \(seen.formatted(.relative(presentation: .named)))")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .opacity(device.isLive ? 1 : 0.6)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HistorySection: View {
    let history: HistoryStore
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
        VStack(spacing: 10) {
            Picker("", selection: $range) {
                ForEach(TimeRange.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            LevelChart(samples: history.samples(since: range.seconds))
        }
    }
}

// MARK: - Alt menü

private struct MenuCard: View {
    let info: BatteryInfo
    let monitor: BatteryMonitor
    var openSettings: () -> Void
    var quit: () -> Void
    @State private var changingLowPower = false

    var body: some View {
        VStack(spacing: 0) {
            MenuRow(symbol: "gearshape.fill", title: "Ayarlar…", chevron: true, action: openSettings)
            divider
            MenuRow(symbol: "battery.100percent", title: "Pil Ayarları…", chevron: true, action: PowerControl.openBatterySettings)
            divider
            HStack(spacing: 12) {
                Image(systemName: info.lowPowerMode ? "leaf.fill" : "leaf")
                    .font(.system(size: 16))
                    .foregroundStyle(info.lowPowerMode ? .yellow : .secondary)
                    .frame(width: 24)
                Text("Düşük Güç Modu").font(.system(size: 14, weight: .medium))
                Spacer()
                if changingLowPower { ProgressView().controlSize(.small) }
                Toggle("", isOn: Binding(get: { info.lowPowerMode }, set: { on in
                    changingLowPower = true
                    PowerControl.setLowPowerMode(on) { _ in
                        changingLowPower = false
                        monitor.refresh()
                    }
                }))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(changingLowPower)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            divider
            MenuRow(symbol: "text.bubble", title: "Geri Bildirim Gönder", chevron: false) {
                NSWorkspace.shared.open(URL(string: "https://github.com/berkecftc/Amper/issues/new")!)
            }
            divider
            Button(action: quit) {
                HStack(spacing: 12) {
                    Image(systemName: "power")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.red)
                        .frame(width: 24)
                    Text("Amper'den Çık").font(.system(size: 14, weight: .medium))
                    Spacer()
                    Text("v" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(HoverButtonStyle())
            .keyboardShortcut("q")
        }
        .card()
    }

    private var divider: some View { Divider().padding(.leading, 52) }
}

private struct MenuRow: View {
    let symbol: String
    let title: String
    let chevron: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16))
                    .frame(width: 24)
                Text(title).font(.system(size: 14, weight: .medium))
                Spacer()
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(HoverButtonStyle())
    }
}

/// Fareyle üzerine gelince hafifçe vurgulanan düz düğme.
struct HoverButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.primary.opacity(configuration.isPressed ? 0.1 : hovering ? 0.05 : 0))
            .onHover { hovering = $0 }
    }
}
