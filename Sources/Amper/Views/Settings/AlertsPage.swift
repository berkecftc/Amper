import SwiftUI

/// Juicy tarzı uyarı ayarları: türe göre gruplanmış kartlar, her biri için efekt düzenleyici.
struct AlertsPage: View {
    @Bindable var alerts: AlertManager
    @State private var editing: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pil bildirimlerini ve görsel efektleri yapılandırın")
                    .foregroundStyle(.secondary)

                SectionTitle(symbol: "gearshape", tint: .secondary, title: "Genel")
                CardRow(symbol: "bell.fill", tint: .blue, title: "Bildirimleri etkinleştir",
                        subtitle: "Pil uyarılarını, ekran uyarılarını ve sesleri göster") {
                    Toggle("", isOn: $alerts.alertsEnabled).labelsHidden().toggleStyle(.switch)
                }
                .settingsCard()

                Group {
                    SectionTitle(symbol: "battery.0percent", tint: .red, title: "Düşük Pil Uyarıları",
                                 info: "Pil bu yüzdenin altına düşünce bildir")
                    thresholdList(.below)
                    addButton("Düşük pil uyarısı ekle", kind: .below)

                    SectionTitle(symbol: "battery.100percent.bolt", tint: .green, title: "Şarj Uyarıları",
                                 info: "Pil şarj olurken bu yüzdeye ulaşınca bildir")
                    thresholdList(.above)
                    addButton("Şarj uyarısı ekle", kind: .above)

                    SectionTitle(symbol: "powerplug.fill", tint: .teal, title: "Güç Kaynağı",
                                 info: "Şarj aleti ve şarj durumu değiştiğinde bildir")
                    ForEach([AlertKind.pluggedIn, .unplugged, .fullyCharged, .chargingPaused]) { fixedRow($0) }

                    SectionTitle(symbol: "waveform.path.ecg", tint: .orange, title: "Cihazlar ve Sağlık",
                                 info: "Bağlı cihazlar, pil sıcaklığı ve pil sağlığı")
                    ForEach([AlertKind.deviceLow, .highTemperature, .healthBelow]) { fixedRow($0) }
                }
                .disabled(!alerts.alertsEnabled)
                .opacity(alerts.alertsEnabled ? 1 : 0.5)

                HStack {
                    Spacer()
                    Button("Varsayılanlara dön") { alerts.rules = AlertManager.defaultRules }
                        .buttonStyle(.link)
                }
                .padding(.top, 8)
            }
            .padding(28)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            // Geliştirme: --edit-alert ile ilk uyarının düzenleyicisini aç
            if CommandLine.arguments.contains("--edit-alert") { editing = alerts.rules.first?.id }
        }
        .sheet(item: Binding(get: { editing.map(EditID.init) }, set: { editing = $0?.id })) { item in
            if let index = alerts.rules.firstIndex(where: { $0.id == item.id }) {
                AlertEditor(rule: $alerts.rules[index], preview: { alerts.preview(alerts.rules[index]) })
            }
        }
    }

    private struct EditID: Identifiable { let id: UUID }

    @ViewBuilder private func thresholdList(_ kind: AlertKind) -> some View {
        let items = alerts.rules.filter { $0.kind == kind }.sorted { $0.threshold < $1.threshold }
        if items.isEmpty {
            Text("Henüz uyarı yok").foregroundStyle(.tertiary).frame(maxWidth: .infinity).settingsCard()
        }
        ForEach(items) { rule in
            AlertCard(rule: rule, toggle: binding(for: rule.id)?.enabled) {
                editing = rule.id
            } delete: {
                alerts.rules.removeAll { $0.id == rule.id }
            }
        }
    }

    @ViewBuilder private func fixedRow(_ kind: AlertKind) -> some View {
        if let rule = alerts.rules.first(where: { $0.kind == kind }) {
            AlertCard(rule: rule, toggle: binding(for: rule.id)?.enabled, edit: { editing = rule.id }, delete: nil)
        } else {
            AlertCard(rule: AlertRule(kind: kind, enabled: false), toggle: Binding(get: { false }, set: { on in
                if on { alerts.addRule(kind) }
            }), edit: { editing = alerts.addRule(kind).id }, delete: nil)
        }
    }

    private func addButton(_ title: String, kind: AlertKind) -> some View {
        HStack {
            Spacer()
            Button {
                editing = alerts.addRule(kind).id
            } label: {
                Label(title, systemImage: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer()
        }
    }

    private func binding(for id: UUID) -> Binding<AlertRule>? {
        guard let index = alerts.rules.firstIndex(where: { $0.id == id }) else { return nil }
        return $alerts.rules[index]
    }
}

/// Juicy'deki gibi tek bir uyarı kartı: simge, eşik etiketi, efekt özeti, ayar ve sil düğmeleri.
private struct AlertCard: View {
    let rule: AlertRule
    var toggle: Binding<Bool>?
    var edit: () -> Void
    var delete: (() -> Void)?

    var body: some View {
        let tint = Color(nsColor: rule.kind.tint)
        HStack(spacing: 14) {
            Image(systemName: rule.kind.symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 6) {
                if rule.kind.usesThreshold && rule.kind != .deviceLow && rule.kind != .highTemperature && rule.kind != .healthBelow {
                    Text(rule.kind.format(rule.threshold))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                } else {
                    HStack(spacing: 8) {
                        Text(rule.kind.title).font(.system(size: 14, weight: .semibold))
                        if rule.kind.usesThreshold {
                            Text(rule.kind.format(rule.threshold))
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(tint)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    }
                }
                Text(rule.enabled ? rule.effectsSummary : "Kapalı")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let toggle {
                Toggle("", isOn: toggle).labelsHidden().toggleStyle(.switch).controlSize(.small)
            }
            circleButton("gearshape.fill", tint: .secondary, help: "Düzenle", action: edit)
            if let delete {
                circleButton("trash", tint: .red, help: "Sil", action: delete)
            }
        }
        .settingsCard()
        .opacity(rule.enabled ? 1 : 0.6)
    }

    private func circleButton(_ symbol: String, tint: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.14), in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// Bir uyarının eşiğini ve ekran efektlerini düzenleyen sayfa.
struct AlertEditor: View {
    @Binding var rule: AlertRule
    var preview: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: rule.kind.symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color(nsColor: rule.kind.tint))
                Text(rule.kind.title).font(.system(size: 18, weight: .bold, design: .rounded))
                Spacer()
                Toggle("Etkin", isOn: $rule.enabled).toggleStyle(.switch)
            }
            .padding(20)
            Divider()

            Form {
                if rule.kind.usesThreshold {
                    Section("Eşik") {
                        HStack {
                            Slider(value: Binding(get: { Double(rule.threshold) }, set: { rule.threshold = Int($0.rounded()) }),
                                   in: Double(rule.kind.range.lowerBound)...Double(rule.kind.range.upperBound))
                                .labelsHidden()
                            Text(rule.kind.format(rule.threshold))
                                .font(.system(.body, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .frame(width: 56, alignment: .trailing)
                            Stepper("", value: $rule.threshold, in: rule.kind.range).labelsHidden()
                        }
                    }
                }

                Section("Ekran uyarısı") {
                    HStack(spacing: 12) {
                        ForEach(ScreenPosition.allCases) { position in
                            PositionOption(position: position, selected: rule.screenPosition == position,
                                           tint: Color(nsColor: rule.kind.tint)) {
                                rule.screenPosition = position
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    Toggle(isOn: $rule.borderGlow) {
                        Text("Kenar parlaması")
                        Text("Ekranın kenarları uyarı renginde nabız gibi parlar")
                    }
                    LabeledContent("Ekranda kalma süresi") {
                        Stepper("\(rule.duration) sn", value: $rule.duration, in: 2...30)
                    }
                    .disabled(rule.screenPosition == .none && !rule.borderGlow)
                }

                Section("Ses ve bildirim") {
                    HStack {
                        Picker("Ses", selection: $rule.sound) {
                            Text("Sessiz").tag("")
                            Divider()
                            ForEach(AlertManager.availableSounds, id: \.self) { Text($0).tag($0) }
                        }
                        Button {
                            if !rule.sound.isEmpty { NSSound(named: NSSound.Name(rule.sound))?.play() }
                        } label: { Image(systemName: "play.fill") }
                        .disabled(rule.sound.isEmpty)
                    }
                    Toggle(isOn: $rule.systemNotification) {
                        Text("macOS bildirimi")
                        Text("Bildirim Merkezi'nde de görünsün")
                    }
                    if rule.kind.canRepeat {
                        Picker("Tekrarla", selection: $rule.repeatMinutes) {
                            ForEach(AlertManager.repeatOptions, id: \.self) { m in
                                Text(m == 0 ? "Tekrarlama" : "Durum sürdükçe \(m) dk'da bir").tag(m)
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                Button {
                    preview()
                } label: {
                    Label("Önizle", systemImage: "play.circle")
                }
                Spacer()
                Button("Bitti") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 560, height: 640)
    }
}

/// Ekran uyarısı konumu seçimi için küçük ekran çizimi.
private struct PositionOption: View {
    let position: ScreenPosition
    let selected: Bool
    let tint: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(selected ? tint : Color.primary.opacity(0.15), lineWidth: selected ? 2 : 1)
                    marker
                }
                .frame(width: 92, height: 58)
                Text(position.title)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var marker: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous).fill(tint)
        switch position {
        case .none:
            Image(systemName: "nosign").foregroundStyle(.tertiary)
        case .center:
            shape.frame(width: 26, height: 22)
        case .top:
            VStack { shape.frame(width: 44, height: 9); Spacer() }.padding(6)
        case .topRight:
            VStack { HStack { Spacer(); shape.frame(width: 30, height: 9) }; Spacer() }.padding(6)
        }
    }
}
