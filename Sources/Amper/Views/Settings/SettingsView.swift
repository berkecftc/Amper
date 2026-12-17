import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, alerts, menuBar, charging, devices, panel, appUsage, battery, about
    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "Genel"
        case .alerts: "Uyarılar"
        case .menuBar: "Menü Çubuğu"
        case .charging: "Şarj"
        case .devices: "Cihazlar"
        case .panel: "Panel"
        case .appUsage: "Uygulama Kullanımı"
        case .battery: "Pil"
        case .about: "Hakkında"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .alerts: "bell.fill"
        case .menuBar: "menubar.rectangle"
        case .charging: "bolt.heart.fill"
        case .devices: "platter.2.filled.iphone"
        case .panel: "rectangle.stack.fill"
        case .appUsage: "square.stack.3d.up.fill"
        case .battery: "minus.plus.batteryblock.fill"
        case .about: "info"
        }
    }

    var colors: [Color] {
        switch self {
        case .general: [Color(red: 0.55, green: 0.85, blue: 0.2), Color(red: 0.35, green: 0.75, blue: 0.15)]
        case .alerts: [Color(red: 0.25, green: 0.85, blue: 0.4), Color(red: 0.1, green: 0.7, blue: 0.3)]
        case .menuBar: [Color(red: 0.2, green: 0.85, blue: 0.6), Color(red: 0.1, green: 0.7, blue: 0.5)]
        case .charging: [Color(red: 0.2, green: 0.85, blue: 0.75), Color(red: 0.1, green: 0.7, blue: 0.65)]
        case .devices: [Color(red: 0.2, green: 0.8, blue: 0.85), Color(red: 0.1, green: 0.65, blue: 0.75)]
        case .panel: [Color(red: 0.2, green: 0.75, blue: 0.95), Color(red: 0.1, green: 0.6, blue: 0.85)]
        case .appUsage: [Color(red: 0.25, green: 0.65, blue: 1.0), Color(red: 0.15, green: 0.5, blue: 0.9)]
        case .battery: [Color(red: 0.35, green: 0.55, blue: 1.0), Color(red: 0.25, green: 0.4, blue: 0.9)]
        case .about: [Color(red: 0.55, green: 0.45, blue: 1.0), Color(red: 0.45, green: 0.3, blue: 0.9)]
        }
    }

    static let main: [SettingsPage] = [.general, .alerts, .menuBar, .charging, .devices, .panel]
    static let insights: [SettingsPage] = [.appUsage, .battery]
    static let amper: [SettingsPage] = [.about]
}

/// Ayarlar penceresinde hangi sayfanın açık olduğunu tutar (dışarıdan da değiştirilebilir).
@MainActor
@Observable
final class SettingsNavigation {
    var page: SettingsPage = .general
}

/// Bütün modeller tek yerde, ayar sayfalarına iletmek için.
struct SettingsModels {
    let settings: AppSettings
    let alerts: AlertManager
    let monitor: BatteryMonitor
    let history: HistoryStore
    let energy: EnergyMonitor
    let devices: DeviceMonitor
    let chargeLimit: ChargeLimitController
}

/// Juicy tarzı, kenar çubuklu ayarlar penceresi.
struct SettingsView: View {
    let models: SettingsModels
    @Bindable var navigation: SettingsNavigation

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    IconTile(page: navigation.page, size: 38)
                    Text(navigation.page.title)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Spacer()
                }
                .padding(.horizontal, 28)
                .padding(.top, 30)
                .padding(.bottom, 18)
                Divider()
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 920, height: 680)
        .tint(.green)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(SettingsPage.main) { item($0) }
            groupTitle("İçgörüler")
            ForEach(SettingsPage.insights) { item($0) }
            groupTitle("Amper")
            ForEach(SettingsPage.amper) { item($0) }
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.top, 44)
        .frame(width: 236)
        .background(Color.primary.opacity(0.025))
    }

    private func groupTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 12)
            .padding(.top, 18)
            .padding(.bottom, 4)
    }

    private func item(_ page: SettingsPage) -> some View {
        let selected = navigation.page == page
        return Button {
            navigation.page = page
        } label: {
            HStack(spacing: 12) {
                IconTile(page: page, size: 28)
                Text(page.title)
                    .font(.system(size: 14, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? .primary : .secondary)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var content: some View {
        let m = models
        switch navigation.page {
        case .general: GeneralTab(settings: m.settings, alerts: m.alerts, history: m.history)
        case .alerts: AlertsPage(alerts: m.alerts)
        case .menuBar: MenuBarPage(settings: m.settings, monitor: m.monitor, devices: m.devices)
        case .charging: ChargingPage(chargeLimit: m.chargeLimit, monitor: m.monitor, alerts: m.alerts)
        case .devices: DevicesPage(devices: m.devices, alerts: m.alerts)
        case .panel: PanelTab(settings: m.settings)
        case .appUsage: AppUsagePage(energy: m.energy)
        case .battery: HealthTab(monitor: m.monitor, history: m.history)
        case .about: AboutPage()
        }
    }
}

// MARK: - Ortak parçalar

struct IconTile: View {
    var symbol: String
    var colors: [Color]
    var size: CGFloat

    init(page: SettingsPage, size: CGFloat) {
        symbol = page.symbol
        colors = page.colors
        self.size = size
    }

    init(symbol: String, color: Color, size: CGFloat) {
        self.symbol = symbol
        colors = [color.opacity(0.95), color.opacity(0.75)]
        self.size = size
    }

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundStyle(.white)
            )
            .frame(width: size, height: size)
            .shadow(color: (colors.first ?? .clear).opacity(0.3), radius: 3, y: 1)
    }
}

/// Juicy tarzı bölüm başlığı: simge + başlık + açıklama.
struct SectionTitle: View {
    let symbol: String
    let tint: Color
    let title: String
    var info: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }
            if let info {
                Label(info, systemImage: "info.circle.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 10)
    }
}

extension View {
    /// Ayarlar sayfalarındaki koyu, yuvarlatılmış kart.
    func settingsCard() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
    }
}

/// Simgeli, başlıklı, açıklamalı ayar satırı.
struct CardRow<Trailing: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing
        }
    }
}
