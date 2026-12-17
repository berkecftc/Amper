import SwiftUI
import UniformTypeIdentifiers

// MARK: - Genel

struct GeneralTab: View {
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
            Section("Bildirimleri dene") {
                LabeledContent("Bildirim izni") {
                    Text(permissionText).foregroundStyle(alerts.authorization == .authorized ? .green : .orange)
                }
                HStack {
                    Button("Bildirim") { alerts.sendTest(position: .none, notification: true) }
                    Button("Ekran ortası") { alerts.sendTest(position: .center, notification: false) }
                    Button("Ekran üstü") { alerts.sendTest(position: .top, notification: false) }
                    Button("Kenar parlaması") { alerts.sendTest(position: .none, notification: false, glow: true) }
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

struct MenuBarTab: View {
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

// MARK: - Panel

struct PanelTab: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section("Görünüm") {
                LabeledContent("Vurgu rengi") {
                    HStack(spacing: 8) {
                        ForEach(PanelAccent.allCases) { accent in
                            Button { settings.accent = accent } label: {
                                ZStack {
                                    if accent == .automatic {
                                        Circle().fill(AngularGradient(colors: [.green, .orange, .red, .green], center: .center))
                                    } else {
                                        Circle().fill(accent.color(for: BatteryInfo(), low: 0, critical: 0))
                                    }
                                    if settings.accent == accent {
                                        Circle().strokeBorder(.white, lineWidth: 2).padding(2)
                                    }
                                }
                                .frame(width: 22, height: 22)
                            }
                            .buttonStyle(.plain)
                            .help(accent.title)
                        }
                    }
                }
                Picker("Panel teması", selection: $settings.panelAppearance) {
                    ForEach(PanelAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Şarj çubuğunda uyarı eşiklerini göster", isOn: $settings.showThresholdTicks)
            }
            Section("Bölümler") {
                Toggle(isOn: $settings.showInfoSection) { Label("Pil Bilgileri", systemImage: "info.circle") }
                Toggle(isOn: $settings.showEnergySection) { Label("Yoğun Enerji Kullanan Uygulamalar", systemImage: "bolt.circle") }
                Toggle(isOn: $settings.showDevicesSection) { Label("Bağlı Cihazlar", systemImage: "airpodspro") }
                Toggle(isOn: $settings.showHistorySection) { Label("Şarj Geçmişi", systemImage: "chart.xyaxis.line") }
            }
            Section {
                Toggle("Pil Bilgileri", isOn: $settings.infoExpanded)
                Toggle("Enerji kullanan uygulamalar", isOn: $settings.energyExpanded)
                Toggle("Bağlı cihazlar", isOn: $settings.devicesExpanded)
                Toggle("Şarj geçmişi", isOn: $settings.historyExpanded)
            } header: {
                Text("Açık başlayan bölümler")
            } footer: {
                Text("Paneldeki başlıklara tıklayarak da açıp kapatabilirsiniz; son durum hatırlanır.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Sağlık

struct HealthTab: View {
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
