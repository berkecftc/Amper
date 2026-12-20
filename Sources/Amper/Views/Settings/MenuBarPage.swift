import SwiftUI

/// Menü çubuğu ikonu ve menü çubuğundaki cihaz pilleri için ayarlar.
struct MenuBarPage: View {
    @Bindable var settings: AppSettings
    let monitor: BatteryMonitor
    let devices: DeviceMonitor

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Menü çubuğunda pilin ve cihazlarınızın nasıl görüneceğini seçin")
                    .foregroundStyle(.secondary)

                previewSection
                styleSection
                colorSection
                textSection
                devicesSection.id("devices")
                thresholdSection
            }
            .padding(28)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            devices.refresh()
            // Geliştirme: --scroll-to devices ile cihaz bölümüne kaydır
            if let i = CommandLine.arguments.firstIndex(of: "--scroll-to"), i + 1 < CommandLine.arguments.count {
                let target = CommandLine.arguments[i + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo(target, anchor: .top) }
            }
        }
        }
    }

    // MARK: Önizleme

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "eye.fill", tint: .blue, title: "Önizleme")
            VStack(spacing: 16) {
                // Menü çubuğu şeridi
                HStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "wifi").foregroundStyle(.secondary)
                    Image(nsImage: icon(monitor.info, devices: shownBadges))
                    Image(systemName: "switch.2").foregroundStyle(.secondary)
                    Text(Date.now.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                HStack(spacing: 10) {
                    scenario("Şarjda", level: 64, charging: true, plugged: true)
                    scenario("Limitte", level: 80, charging: false, plugged: true)
                    scenario("Düşük", level: max(1, settings.lowLevel - 3), charging: false, plugged: false)
                    scenario("Kritik", level: max(1, settings.criticalLevel - 3), charging: false, plugged: false)
                }
            }
            .settingsCard()
        }
    }

    private func scenario(_ label: String, level: Int, charging: Bool, plugged: Bool) -> some View {
        VStack(spacing: 6) {
            Image(nsImage: icon(sample(level: level, charging: charging, plugged: plugged), devices: []))
                .frame(height: 22)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Stil

    private var styleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "battery.100percent", tint: .green, title: "Mac Pili")
            VStack(alignment: .leading, spacing: 14) {
                CardRow(symbol: "laptopcomputer", tint: .green, title: "Mac pilini göster",
                        subtitle: "Kapatırsanız menü çubuğunda yalnızca seçtiğiniz cihazlar görünür") {
                    Toggle("", isOn: $settings.showMacBatteryInMenuBar).labelsHidden().toggleStyle(.switch)
                }
                Divider()
                Text("Stil").font(.system(size: 13, weight: .semibold))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                    ForEach(IconStyle.allCases) { style in
                        styleTile(style)
                    }
                }
                Divider()
                Toggle("Şarj olurken şimşek göster", isOn: $settings.showChargingBolt)
                Toggle("Kalan süreyi göster (ör. 1:25)", isOn: $settings.showTimeRemaining)
                Toggle("Tam şarjlıyken yüzdeyi gizle", isOn: $settings.hidePercentWhenFull)
            }
            .settingsCard()
            .disabled(!settings.showMacBatteryInMenuBar)
        }
    }

    private func styleTile(_ style: IconStyle) -> some View {
        let selected = settings.iconStyle == style
        var info = sample(level: monitor.info.level, charging: true, plugged: true)
        info.timeToFull = nil
        return Button {
            settings.iconStyle = style
        } label: {
            VStack(spacing: 8) {
                Image(nsImage: icon(info, devices: [], style: style))
                    .frame(height: 30)
                    .frame(maxWidth: .infinity)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(style.title)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 28, alignment: .top)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? Color(nsColor: settings.iconTint.color) : Color.primary.opacity(0.1),
                              lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Renk

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "paintpalette.fill", tint: .pink, title: "Renk")
            VStack(alignment: .leading, spacing: 14) {
                Picker("Renk modu", selection: $settings.colorMode) {
                    ForEach(ColorMode.allCases) { Text($0.title).tag($0) }
                }
                Divider()
                HStack {
                    Text("Vurgu rengi")
                    Spacer()
                    HStack(spacing: 10) {
                        ForEach(MenuBarTint.allCases) { tint in
                            let selected = settings.iconTint == tint
                            Button {
                                settings.iconTint = tint
                            } label: {
                                Circle()
                                    .fill(Color(nsColor: tint.color))
                                    .frame(width: 22, height: 22)
                                    .overlay(Circle().strokeBorder(.white.opacity(selected ? 0.9 : 0), lineWidth: 2))
                                    .overlay(Circle().strokeBorder(Color(nsColor: tint.color), lineWidth: 2).padding(-4)
                                        .opacity(selected ? 1 : 0))
                            }
                            .buttonStyle(.plain)
                            .help(tint.title)
                        }
                    }
                }
                .disabled(settings.colorMode == .monochrome)
                Text("Vurgu rengi şarj olurken (ve \"Her zaman renkli\" modunda) kullanılır. Düşük pilde turuncu, kritikte kırmızı olur.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .settingsCard()
        }
    }

    // MARK: Yazı

    private var textSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "textformat", tint: .orange, title: "Yazı")
            VStack(alignment: .leading, spacing: 14) {
                Picker("Yüzde biçimi", selection: $settings.percentFormat) {
                    ForEach(PercentFormat.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Kalın yazı", isOn: $settings.boldMenuBarText)
            }
            .settingsCard()
        }
    }

    // MARK: Cihazlar

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "iphone", tint: .cyan, title: "Menü Çubuğunda Cihazlar",
                         info: "iPhone gibi bağlı cihazların pilini menü çubuğunda gösterin")
            VStack(alignment: .leading, spacing: 14) {
                CardRow(symbol: "platter.2.filled.iphone", tint: .cyan, title: "Cihaz pillerini göster",
                        subtitle: !settings.menuBarDevicesCustomized
                            ? "Otomatik: bağlı iPhone'unuz gösterilir. Aşağıdan başka cihazlar da seçebilirsiniz."
                            : "Seçtiğiniz cihazlar gösterilir") {
                    Toggle("", isOn: $settings.showDevicesInMenuBar).labelsHidden().toggleStyle(.switch)
                }

                let available = devices.devices.filter { $0.level != nil }
                let shown = Set(settings.menuBarDevices(from: devices.devices).map(\.name))
                if settings.showDevicesInMenuBar {
                    Divider()
                    if available.isEmpty {
                        Text(devices.isLoading ? "Cihazlar aranıyor…" : "Pil bilgisi paylaşan bağlı cihaz bulunamadı. iPhone'unuzun Bluetooth ile bağlı olduğundan emin olun.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(available) { device in
                        HStack(spacing: 12) {
                            Image(systemName: device.symbol)
                                .font(.system(size: 16))
                                .frame(width: 26)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(device.name)
                                if let seen = device.lastSeen {
                                    Text("Bağlı değil · son değer \(seen.formatted(.relative(presentation: .named)))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text("%\(device.level ?? 0)")
                                .font(.system(.body, design: .rounded).weight(.semibold))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Toggle("", isOn: Binding(
                                get: { shown.contains(device.name) },
                                set: { settings.setMenuBarDevice(device.name, shown: $0, available: devices.devices) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }
                    }
                    if settings.menuBarDevicesCustomized {
                        Button("Otomatik seçime dön (iPhone)") { settings.resetMenuBarDevices() }
                            .buttonStyle(.link)
                            .font(.caption)
                    }
                    Divider()
                    Toggle(isOn: $settings.showLastKnownDevices) {
                        Text("Bağlı değilken son bilinen değeri göster")
                        Text("iPhone Bluetooth bağlantısını sık sık kapatır; son değer soluk gösterilir")
                    }
                    Toggle("Cihaz simgesini göster", isOn: $settings.deviceShowIcon)
                    Picker("Konum", selection: $settings.devicesOnLeft) {
                        Text("Mac pilinin solunda").tag(true)
                        Text("Mac pilinin sağında").tag(false)
                    }
                }
            }
            .settingsCard()
        }
    }

    // MARK: Eşikler

    private var thresholdSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "slider.horizontal.3", tint: .red, title: "Renk Eşikleri",
                         info: "Mac ve cihaz pilleri bu seviyelerin altında renk değiştirir")
            VStack(alignment: .leading, spacing: 10) {
                Stepper("Düşük (turuncu): %\(settings.lowLevel)", value: $settings.lowLevel, in: 5...50, step: 5)
                Stepper("Kritik (kırmızı): %\(settings.criticalLevel)", value: $settings.criticalLevel,
                        in: 1...max(1, settings.lowLevel - 1))
            }
            .settingsCard()
        }
    }

    // MARK: Yardımcılar

    private var shownBadges: [MenuBarIconRenderer.DeviceBadge] {
        settings.menuBarDevices(from: devices.devices).compactMap { d in
            d.level.map { .init(symbol: d.symbol, level: $0, stale: !d.isLive) }
        }
    }

    private func sample(level: Int, charging: Bool, plugged: Bool) -> BatteryInfo {
        var info = monitor.info
        info.hasBattery = true
        info.level = level
        info.isCharging = charging
        info.isPluggedIn = plugged
        info.timeToFull = charging ? 75 : nil
        info.timeToEmpty = plugged ? nil : (info.timeToEmpty ?? 190)
        return info
    }

    private func icon(_ info: BatteryInfo, devices: [MenuBarIconRenderer.DeviceBadge], style: IconStyle? = nil) -> NSImage {
        var o = MenuBarIconRenderer.Options(settings)
        if let style { o.style = style; o.showMacBattery = true }
        o.devices = devices
        return MenuBarIconRenderer.image(info: info, options: o)
    }
}
