import Combine
import SwiftUI

// MARK: - Şarj

struct ChargingPage: View {
    let chargeLimit: ChargeLimitController
    let monitor: BatteryMonitor
    @Bindable var alerts: AlertManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pil ömrünü uzatmak için şarjı belirli bir seviyede durdurun")
                    .foregroundStyle(.secondary)

                if !chargeLimit.isSupported {
                    CardRow(symbol: "exclamationmark.triangle.fill", tint: .orange, title: "Bu Mac desteklemiyor",
                            subtitle: chargeLimit.lastError ?? "Şarj limiti macOS 26 ve üstü, Apple Silicon Mac'lerde kullanılabilir.") { EmptyView() }
                        .settingsCard()
                } else {
                    limitSection
                    statusSection
                    notifySection
                }
            }
            .padding(28)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onAppear { chargeLimit.refresh() }
    }

    private var limitSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "leaf.fill", tint: .green, title: "Şarj Limiti",
                         info: "macOS'un yerleşik şarj limitini kullanır: şarjı donanım durdurur; uykuda ve Amper kapalıyken de geçerlidir.")

            VStack(spacing: 16) {
                CardRow(symbol: "bolt.shield.fill", tint: .green, title: "Şarj limitini etkinleştir",
                        subtitle: "Şarj, seçilen seviyeye ulaşınca durur") {
                    Toggle("", isOn: Binding(get: { chargeLimit.isEnabled }, set: { chargeLimit.setEnabled($0) }))
                        .labelsHidden().toggleStyle(.switch)
                }
                Divider()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Şarjı şu seviyede durdur").font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 8) {
                        ForEach(chargeLimit.availableLimits, id: \.self) { value in
                            let selected = chargeLimit.limit == value
                            Button {
                                chargeLimit.setLimit(value)
                            } label: {
                                Text("%\(value)")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .foregroundStyle(selected ? .white : .primary)
                                    .background(selected ? Color.green : Color.primary.opacity(0.07),
                                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("macOS yalnızca bu değerlere izin verir. %80, pil ömrü ile kullanım süresi arasında iyi bir dengedir.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .disabled(!chargeLimit.isEnabled)
                .opacity(chargeLimit.isEnabled ? 1 : 0.5)
                Divider()
                CardRow(symbol: "arrow.uturn.up.circle.fill", tint: .blue, title: "Bir kere %100'e şarj et",
                        subtitle: "Uzun bir yolculuk öncesi gibi; pil dolunca limit kendiliğinden geri açılır") {
                    Toggle("", isOn: Binding(get: { chargeLimit.isChargingToFull },
                                             set: { chargeLimit.chargeToFullOnce($0) }))
                        .labelsHidden().toggleStyle(.switch)
                }
                .disabled(!chargeLimit.isEnabled)
                .opacity(chargeLimit.isEnabled ? 1 : 0.5)
            }
            .settingsCard()

            if let error = chargeLimit.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.system(size: 12.5))
            }
        }
    }

    private var statusSection: some View {
        let info = monitor.info
        let (text, symbol, tint): (String, String, Color) =
            if info.isChargingPaused { ("Şarj %\(info.level) seviyesinde duraklatıldı · pil korunuyor", "leaf.fill", .green) }
            else if info.isCharging { ("Şarj oluyor · %\(info.level)", "bolt.fill", .green) }
            else if info.isPluggedIn { ("Adaptöre bağlı · %\(info.level)", "powerplug.fill", .secondary) }
            else { ("Pil gücüyle çalışıyor · %\(info.level)", "battery.75percent", .secondary) }
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "waveform.path.ecg", tint: .teal, title: "Durum")
            VStack(spacing: 14) {
                CardRow(symbol: symbol, tint: tint, title: text,
                        subtitle: stateText) { EmptyView() }
                Divider()
                CardRow(symbol: "gearshape.2.fill", tint: .gray, title: "macOS Pil ayarları",
                        subtitle: "Optimize edilmiş şarj ve diğer pil seçenekleri") {
                    Button("Aç", action: PowerControl.openBatterySettings)
                }
            }
            .settingsCard()
        }
    }

    private var stateText: String {
        switch chargeLimit.state {
        case .on: "Limit açık: şarj %\(chargeLimit.limit) seviyesinde durur"
        case .temporarilyOff: "Limit geçici olarak askıda: pil %100'e şarj ediliyor"
        case .off: "Limit kapalı: pil %100'e kadar şarj olur"
        case .unknown: "Limit durumu okunamadı"
        }
    }

    private var notifySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(symbol: "bell.fill", tint: .green, title: "Bildirim")
            CardRow(symbol: "leaf.fill", tint: .green, title: "Limit devreye girince bildir",
                    subtitle: "Ses ve ekran efektlerini Uyarılar sayfasından değiştirebilirsiniz") {
                Toggle("", isOn: pausedRuleBinding).labelsHidden().toggleStyle(.switch)
            }
            .settingsCard()
        }
    }

    private var pausedRuleBinding: Binding<Bool> {
        Binding(
            get: { alerts.rules.first { $0.kind == .chargingPaused }?.enabled ?? false },
            set: { on in
                if let i = alerts.rules.firstIndex(where: { $0.kind == .chargingPaused }) {
                    alerts.rules[i].enabled = on
                } else if on {
                    alerts.addRule(.chargingPaused)
                }
            }
        )
    }
}

// MARK: - Cihazlar

struct DevicesPage: View {
    let devices: DeviceMonitor
    @Bindable var alerts: AlertManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("iPhone, AirPods, fare ve klavye gibi Bluetooth cihazlarınızın pil seviyeleri")
                    .foregroundStyle(.secondary)

                HStack {
                    SectionTitle(symbol: "platter.2.filled.iphone", tint: .cyan, title: "Bağlı Cihazlar")
                    Spacer()
                    Button {
                        devices.refresh()
                    } label: {
                        Label("Yenile", systemImage: "arrow.clockwise")
                    }
                    .disabled(devices.isLoading)
                }
                DeviceList(devices: devices, accent: .green)
                    .settingsCard()

                SectionTitle(symbol: "bell.fill", tint: .orange, title: "Düşük Pil Uyarısı",
                             info: "Bir cihazın pili bu seviyenin altına düşünce bildir")
                if let index = alerts.rules.firstIndex(where: { $0.kind == .deviceLow }) {
                    CardRow(symbol: "battery.25percent", tint: .orange, title: "Cihaz pili %\(alerts.rules[index].threshold) altına düşünce",
                            subtitle: alerts.rules[index].effectsSummary) {
                        HStack {
                            Stepper("", value: $alerts.rules[index].threshold, in: 5...50, step: 5).labelsHidden()
                            Toggle("", isOn: $alerts.rules[index].enabled).labelsHidden().toggleStyle(.switch)
                        }
                    }
                    .settingsCard()
                } else {
                    Button("Cihaz pil uyarısı ekle") { alerts.addRule(.deviceLow) }
                }

                CardRow(symbol: "info.circle.fill", tint: .blue, title: "Bir cihaz görünmüyor mu?",
                        subtitle: "Cihaz Bluetooth ile bağlı olmalı. Pil servisini paylaşmayan cihazlar \"pil bilgisi yok\" olarak listelenir. İlk kullanımda macOS Bluetooth izni ister.") {
                    Button("Bluetooth ayarları") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Bluetooth-Settings.extension")!)
                    }
                }
                .settingsCard()
            }
            .padding(28)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onAppear { devices.refresh() }
    }
}

// MARK: - Uygulama kullanımı

struct AppUsagePage: View {
    let energy: EnergyMonitor
    @State private var timer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Şu anda en çok enerji harcayan uygulamalar")
                    .foregroundStyle(.secondary)
                HStack {
                    SectionTitle(symbol: "bolt.circle.fill", tint: .yellow, title: "Yoğun Enerji Kullananlar")
                    Spacer()
                    if let date = energy.lastUpdate {
                        Text(date.formatted(date: .omitted, time: .standard))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        energy.refresh()
                    } label: {
                        Label("Yenile", systemImage: "arrow.clockwise")
                    }
                    .disabled(energy.isLoading)
                }
                EnergyList(energy: energy)
                    .settingsCard()
                Text("Değerler macOS'un enerji etkisi puanıdır (Etkinlik Monitörü'ndeki \"Enerji Etkisi\"). Liste 10 saniyede bir yenilenir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onAppear { energy.refresh() }
        .onReceive(timer) { _ in energy.refresh() }
    }
}

// MARK: - Hakkında

struct AboutPage: View {
    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 128, height: 128)
            Text("Amper")
                .font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Sürüm \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "geliştirme")")
                .foregroundStyle(.secondary)
            Text("Mac için özel pil uyarıları, şarj limiti, pil sağlığı takibi\nve daha iyi bir menü çubuğu ikonu.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button("GitHub'da aç") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/berkecftc/Amper")!)
                }
                Button("Sorun bildir") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/berkecftc/Amper/issues/new")!)
                }
            }
            .padding(.top, 6)
            Spacer()
            Text("MIT Lisansı").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}
