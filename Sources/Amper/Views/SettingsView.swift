import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Bindable var alerts: AlertManager
    let monitor: BatteryMonitor
    let history: HistoryStore

    var body: some View {
        TabView {
            GeneralTab(settings: settings, alerts: alerts, history: history)
                .tabItem { Label("Genel", systemImage: "gearshape") }
            MenuBarTab(settings: settings, monitor: monitor)
                .tabItem { Label("Menü Çubuğu", systemImage: "menubar.rectangle") }
            AlertsTab(alerts: alerts)
                .tabItem { Label("Uyarılar", systemImage: "bell.badge") }
            HealthTab(monitor: monitor, history: history)
                .tabItem { Label("Sağlık", systemImage: "heart.text.square") }
        }
        .frame(width: 540, height: 480)
    }
}

// MARK: - Genel

private struct GeneralTab: View {
    @Bindable var settings: AppSettings
    let alerts: AlertManager
    let history: HistoryStore
    @State private var launchAtLogin = false
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section {
                Toggle("Oturum açıldığında Amper'i başlat", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, new in
                        settings.launchAtLogin = new
                        launchAtLogin = settings.launchAtLogin
                    }
            }
            Section("Bildirimler") {
                LabeledContent("İzin durumu") {
                    Text(permissionText).foregroundStyle(alerts.authorization == .authorized ? .green : .orange)
                }
                HStack {
                    Button("Test bildirimi gönder") { alerts.sendTest() }
                    if alerts.authorization == .denied {
                        Button("Sistem Ayarları'nı aç") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                        }
                    }
                }
            }
            Section("Veriler") {
                LabeledContent("Kayıtlı ölçüm", value: "\(history.samples.count) seviye · \(history.snapshots.count) sağlık")
                Button("Geçmişi temizle…", role: .destructive) { confirmClear = true }
            }
            Section {
                LabeledContent("Sürüm", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "geliştirme")
            }
        }
        .formStyle(.grouped)
        .onAppear {
            launchAtLogin = settings.launchAtLogin
            alerts.refreshAuthorization()
        }
        .confirmationDialog("Tüm şarj ve sağlık geçmişi silinsin mi?", isPresented: $confirmClear) {
            Button("Geçmişi sil", role: .destructive) { history.clear() }
        } message: {
            Text("Bu işlem geri alınamaz.")
        }
    }

    private var permissionText: String {
        switch alerts.authorization {
        case .authorized, .provisional, .ephemeral: "İzin verildi"
        case .denied: "Reddedildi"
        default: "Henüz sorulmadı"
        }
    }
}

// MARK: - Menü çubuğu

private struct MenuBarTab: View {
    @Bindable var settings: AppSettings
    let monitor: BatteryMonitor

    var body: some View {
        Form {
            Section("Önizleme") {
                HStack(spacing: 24) {
                    preview(level: monitor.info.level, charging: monitor.info.isCharging, plugged: monitor.info.isPluggedIn, label: "Şu an")
                    preview(level: 64, charging: true, plugged: true, label: "Şarjda")
                    preview(level: max(1, settings.lowLevel - 3), charging: false, plugged: false, label: "Düşük")
                    preview(level: max(1, settings.criticalLevel - 3), charging: false, plugged: false, label: "Kritik")
                }
                .frame(maxWidth: .infinity)
            }
            Section("Görünüm") {
                Picker("Stil", selection: $settings.iconStyle) {
                    ForEach(IconStyle.allCases) { Text($0.title).tag($0) }
                }
                Picker("Renk", selection: $settings.colorMode) {
                    ForEach(ColorMode.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Şarj olurken şimşek göster", isOn: $settings.showChargingBolt)
                Toggle("Kalan süreyi göster", isOn: $settings.showTimeRemaining)
                Toggle("Tam şarjlıyken yüzdeyi gizle", isOn: $settings.hidePercentWhenFull)
            }
            Section("Renk eşikleri") {
                Stepper("Düşük (turuncu): %\(settings.lowLevel)", value: $settings.lowLevel, in: 5...50, step: 5)
                Stepper("Kritik (kırmızı): %\(settings.criticalLevel)", value: $settings.criticalLevel, in: 1...max(1, settings.lowLevel - 1))
            }
        }
        .formStyle(.grouped)
    }

    private func preview(level: Int, charging: Bool, plugged: Bool, label: String) -> some View {
        var info = monitor.info
        info.hasBattery = true
        info.level = level
        info.isCharging = charging
        info.isPluggedIn = plugged
        info.timeToFull = charging ? 75 : nil
        info.timeToEmpty = charging ? nil : (info.timeToEmpty ?? 190)
        let image = MenuBarIconRenderer.image(info: info, options: .init(settings))
        return VStack(spacing: 6) {
            Image(nsImage: image)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Uyarılar

private struct AlertsTab: View {
    @Bindable var alerts: AlertManager

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    ForEach($alerts.rules) { $rule in
                        RuleRow(rule: $rule) {
                            alerts.rules.removeAll { $0.id == rule.id }
                        }
                    }
                    if alerts.rules.isEmpty {
                        Text("Henüz uyarı yok. Aşağıdan ekleyin.").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Özel pil uyarıları")
                } footer: {
                    Text("Seviye uyarıları her eşik geçişinde bir kez gelir; durum düzelince tekrar kurulur.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            HStack {
                Menu {
                    ForEach(AlertKind.allCases) { kind in
                        Button { alerts.addRule(kind) } label: { Label(kind.title, systemImage: kind.symbol) }
                    }
                } label: {
                    Label("Uyarı ekle", systemImage: "plus")
                }
                .fixedSize()
                Spacer()
                Button("Varsayılanlara dön") { alerts.rules = AlertManager.defaultRules }
            }
            .padding([.horizontal, .bottom], 20)
        }
    }
}

private struct RuleRow: View {
    @Binding var rule: AlertRule
    var delete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $rule.enabled).labelsHidden().toggleStyle(.switch).controlSize(.small)
            Image(systemName: rule.kind.symbol)
                .frame(width: 22)
                .foregroundStyle(rule.enabled ? .green : .secondary)
            Picker("", selection: $rule.kind) {
                ForEach(AlertKind.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .frame(maxWidth: 220)
            if rule.kind.usesThreshold {
                Stepper(value: $rule.threshold, in: 1...100) {
                    Text("%\(rule.threshold)").monospacedDigit().frame(width: 40, alignment: .trailing)
                }
            }
            Spacer()
            Button {
                rule.playSound.toggle()
            } label: {
                Image(systemName: rule.playSound ? "speaker.wave.2.fill" : "speaker.slash")
            }
            .buttonStyle(.borderless)
            .help(rule.playSound ? "Sesli" : "Sessiz")
            Button(role: .destructive, action: delete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Sil")
        }
        .opacity(rule.enabled ? 1 : 0.6)
    }
}

// MARK: - Sağlık

private struct HealthTab: View {
    let monitor: BatteryMonitor
    let history: HistoryStore

    var body: some View {
        let info = monitor.info
        Form {
            Section("Şu anki durum") {
                HealthSummary(info: info)
                LabeledContent("Döngü sayısı", value: info.cycleCount.map(String.init) ?? "—")
                LabeledContent("Tasarım kapasitesi", value: info.designCapacity.map { "\($0) mAh" } ?? "—")
                LabeledContent("Azami kapasite", value: info.maxCapacity.map { "\($0) mAh" } ?? "—")
                LabeledContent("Anlık şarj", value: info.currentCapacity.map { "\($0) mAh" } ?? "—")
                if let t = info.temperature { LabeledContent("Sıcaklık", value: String(format: "%.1f °C", t)) }
                if let s = info.serial { LabeledContent("Seri no", value: s) }
            }
            Section {
                HealthChart(snapshots: history.snapshots)
                if let first = history.snapshots.first, let last = history.snapshots.last, first.date != last.date {
                    let loss = first.healthPercent - last.healthPercent
                    let cycles = last.cycleCount - first.cycleCount
                    Text("\(first.date.formatted(date: .abbreviated, time: .omitted)) tarihinden bu yana \(String(format: "%.1f", loss)) puan kapasite kaybı, \(cycles) döngü.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                HStack {
                    Text("Sağlık geçmişi")
                    Spacer()
                    Button("CSV olarak dışa aktar…", action: exportCSV)
                        .controlSize(.small)
                        .disabled(history.snapshots.isEmpty)
                }
            }
            Section("Son 7 günün şarj seviyesi") {
                LevelChart(samples: history.samples, height: 120)
            }
        }
        .formStyle(.grouped)
    }

    private func exportCSV() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "amper-pil-sagligi.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        if panel.runModal() == .OK, let url = panel.url {
            try? history.exportCSV().write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
