import AppKit

/// Menü çubuğu için özel pil ikonu çizer.
///
/// Görüntü bir çizim bloğuyla oluşturulur; böylece AppKit her çizimde
/// menü çubuğunun o anki görünümüne (açık/koyu) göre renkleri çözer.
enum MenuBarIconRenderer {
    /// Menü çubuğunda gösterilecek bağlı cihaz (ör. iPhone).
    struct DeviceBadge: Equatable {
        var symbol: String
        var level: Int
        /// Cihaz bağlı değil; gösterilen son bilinen değer (soluk çizilir).
        var stale = false
    }

    struct Options {
        var style: IconStyle
        var colorMode: ColorMode
        var tint: MenuBarTint = .green
        var percentFormat: PercentFormat = .trailing
        var boldText = false
        var showBolt: Bool
        var showTime: Bool
        var hidePercentWhenFull: Bool
        var showMacBattery = true
        var lowLevel: Int
        var criticalLevel: Int
        var devices: [DeviceBadge] = []
        var deviceShowIcon = true
        var devicesOnLeft = true
    }

    @MainActor static func options(from s: AppSettings) -> Options {
        Options(style: s.iconStyle, colorMode: s.colorMode, tint: s.iconTint, percentFormat: s.percentFormat,
                boldText: s.boldMenuBarText, showBolt: s.showChargingBolt,
                showTime: s.showTimeRemaining, hidePercentWhenFull: s.hidePercentWhenFull,
                showMacBattery: s.showMacBatteryInMenuBar,
                lowLevel: s.lowLevel, criticalLevel: s.criticalLevel,
                deviceShowIcon: s.deviceShowIcon, devicesOnLeft: s.devicesOnLeft)
    }

    private static let height: CGFloat = 18
    private static let bodySize = NSSize(width: 28, height: 13)
    private static let pillHeight: CGFloat = 14
    private static let boltSize = NSSize(width: 7, height: 11)
    private static let spacing: CGFloat = 3
    private static let groupSpacing: CGFloat = 8

    /// Çizimin bir parçası: genişliği, sonrasındaki boşluk ve çizim bloğu.
    private struct Part {
        var width: CGFloat
        var gapAfter: CGFloat = spacing
        var draw: (_ x: CGFloat, _ midY: CGFloat) -> Void
    }

    static func image(info: BatteryInfo, options o: Options) -> NSImage {
        let template = o.colorMode == .monochrome
        if !info.hasBattery && o.devices.isEmpty {
            let img = NSImage(systemSymbolName: "powerplug.fill", accessibilityDescription: "Güç adaptörü")!
            img.isTemplate = true
            return img
        }
        let macParts = info.hasBattery && o.showMacBattery ? batteryParts(info: info, o: o, template: template) : []
        let deviceParts = o.devices.flatMap { devicePart($0, o: o, template: template) }

        var parts: [Part]
        if macParts.isEmpty {
            parts = deviceParts
        } else if deviceParts.isEmpty {
            parts = macParts
        } else if o.devicesOnLeft {
            var d = deviceParts
            d[d.count - 1].gapAfter = groupSpacing
            parts = d + macParts
        } else {
            var m = macParts
            m[m.count - 1].gapAfter = groupSpacing
            parts = m + deviceParts
        }
        if parts.isEmpty {
            let img = NSImage(systemSymbolName: "battery.100percent", accessibilityDescription: "Amper")!
            img.isTemplate = true
            return img
        }

        let width = parts.reduce(0) { $0 + $1.width } + parts.dropLast().reduce(0) { $0 + $1.gapAfter }
        let image = NSImage(size: NSSize(width: max(1, ceil(width)), height: height), flipped: false) { _ in
            var x: CGFloat = 0
            for part in parts {
                part.draw(x, height / 2)
                x += part.width + part.gapAfter
            }
            return true
        }
        image.isTemplate = template
        var description = info.hasBattery ? "Pil %\(info.level)" : "Amper"
        for d in o.devices { description += ", cihaz %\(d.level)" }
        image.accessibilityDescription = description
        return image
    }

    // MARK: - Mac pili

    private static func batteryParts(info: BatteryInfo, o: Options, template: Bool) -> [Part] {
        let level = max(0, min(100, info.level))
        let full = level >= 100 && info.isPluggedIn
        let percentHidden = o.hidePercentWhenFull && full
        let showBolt = o.showBolt && (info.isCharging || info.isPluggedIn)
        let fill = fillColor(level: level, info: info, options: o)
        let percentString = o.percentFormat.format(level)
        var parts: [Part] = []

        switch o.style {
        case .pill:
            parts.append(pillPart(level: level, text: percentHidden ? nil : "\(level)", bolt: showBolt,
                                  fill: fill, colored: !template && isColored(fill), template: template))
        case .percentOnly:
            if !percentHidden {
                let color: NSColor = (o.colorMode == .colorful || isAlert(level, info, o)) && !template ? fill : fg(template)
                parts.append(textPart(percentString, font: textFont(o), color: color))
            }
            if showBolt { parts.append(boltPart(o: o, template: template)) }
        case .percentInside, .percentBeside, .batteryOnly:
            parts.append(outlinedBatteryPart(level: level, insideText: o.style == .percentInside && !percentHidden,
                                             fill: fill, template: template, bold: o.boldText))
            if showBolt { parts.append(boltPart(o: o, template: template)) }
            if o.style == .percentBeside && !percentHidden {
                parts.append(textPart(percentString, font: textFont(o), color: fg(template)))
            }
        }

        let minutes = info.isCharging ? info.timeToFull : info.timeToEmpty
        if o.showTime, let minutes {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: o.boldText ? .semibold : .regular)
            parts.append(textPart(Format.shortDuration(minutes), font: font, color: fg(template).withAlphaComponent(0.75)))
        }
        return parts
    }

    /// Klasik çerçeveli pil; dolu kısımda yüzde oyularak yazılır.
    private static func outlinedBatteryPart(level: Int, insideText: Bool, fill: NSColor, template: Bool, bold: Bool) -> Part {
        Part(width: bodySize.width + 2.5) { x, midY in
            let fg = fg(template)
            let dim = fg.withAlphaComponent(0.45)
            let body = NSRect(x: x, y: midY - bodySize.height / 2, width: bodySize.width, height: bodySize.height)
            let outline = NSBezierPath(roundedRect: body.insetBy(dx: 0.5, dy: 0.5), xRadius: 3.8, yRadius: 3.8)
            outline.lineWidth = 1
            dim.setStroke()
            outline.stroke()

            let nub = NSRect(x: body.maxX + 1, y: midY - 2.4, width: 1.5, height: 4.8)
            dim.setFill()
            NSBezierPath(roundedRect: nub, xRadius: 0.75, yRadius: 0.75).fill()

            let inner = body.insetBy(dx: 2, dy: 2)
            let fillWidth = level == 0 ? 0 : max(2.5, inner.width * CGFloat(level) / 100)
            let fillRect = NSRect(x: inner.minX, y: inner.minY, width: fillWidth, height: inner.height)
            fill.setFill()
            NSBezierPath(roundedRect: fillRect, xRadius: 1.8, yRadius: 1.8).fill()

            guard insideText, let ctx = NSGraphicsContext.current?.cgContext else { return }
            let text = "\(level)"
            let font = NSFont.monospacedDigitSystemFont(ofSize: level == 100 ? 9 : 10, weight: bold ? .heavy : .bold)
            let size = (text as NSString).size(withAttributes: [.font: font])
            let p = NSPoint(x: body.midX - size.width / 2, y: body.midY - size.height / 2 + 0.25)

            // Dolu kısımda metni oyarak (arka plan görünsün) çiz.
            ctx.saveGState()
            ctx.clip(to: fillRect)
            ctx.setBlendMode(.destinationOut)
            (text as NSString).draw(at: p, withAttributes: [.font: font, .foregroundColor: NSColor.black])
            ctx.restoreGState()

            // Boş kısımda metni normal renkte çiz.
            ctx.saveGState()
            ctx.clip(to: NSRect(x: fillRect.maxX, y: body.minY, width: body.maxX - fillRect.maxX, height: body.height))
            (text as NSString).draw(at: p, withAttributes: [.font: font, .foregroundColor: fg])
            ctx.restoreGState()
        }
    }

    /// Renkli dolu pil: dolu kısım düz renk, boş kısım soluk; yüzde ve şimşek beyaz.
    private static func pillPart(level: Int, text: String?, bolt: Bool, fill: NSColor, colored: Bool, template: Bool) -> Part {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        let textSize = text.map { ($0 as NSString).size(withAttributes: [.font: font]) } ?? .zero
        let miniBolt = NSSize(width: 6, height: 9.5)
        let content = ceil(textSize.width) + (bolt ? miniBolt.width + (text == nil ? 0 : 1.5) : 0)
        let bodyWidth = max(30, content + 10)
        return Part(width: bodyWidth + 2.5) { x, midY in
            let body = NSRect(x: x, y: midY - pillHeight / 2, width: bodyWidth, height: pillHeight)
            let shape = NSBezierPath(roundedRect: body, xRadius: 4.5, yRadius: 4.5)

            // Boş kısım soluk, dolu kısım düz renk
            fill.withAlphaComponent(0.35).setFill()
            shape.fill()
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            fill.setFill()
            NSRect(x: body.minX, y: body.minY, width: body.width * CGFloat(level) / 100, height: body.height).fill()
            NSGraphicsContext.restoreGraphicsState()
            // Uç
            fill.withAlphaComponent(0.6).setFill()
            let nub = NSRect(x: body.maxX + 1, y: midY - 2.5, width: 1.5, height: 5)
            NSBezierPath(roundedRect: nub, xRadius: 0.75, yRadius: 0.75).fill()

            // Dolu kısımda: renkliyse beyaz, tek renkte arka plan görünsün diye oyulmuş yazı.
            // Boş (soluk) kısımda: okunaklı olsun diye normal metin rengi.
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            let split = body.minX + body.width * CGFloat(level) / 100
            let filledRect = NSRect(x: body.minX, y: body.minY, width: split - body.minX, height: body.height)
            let emptyRect = NSRect(x: split, y: body.minY, width: body.maxX - split, height: body.height)
            func drawContent(_ ink: NSColor) {
                var cx = body.midX - content / 2
                if let text {
                    (text as NSString).draw(at: NSPoint(x: cx, y: midY - textSize.height / 2 + 0.25),
                                            withAttributes: [.font: font, .foregroundColor: ink])
                    cx += ceil(textSize.width) + 1.5
                }
                if bolt {
                    ink.setFill()
                    boltPath(in: NSRect(x: cx, y: midY - miniBolt.height / 2, width: miniBolt.width, height: miniBolt.height)).fill()
                }
            }
            ctx.saveGState()
            ctx.clip(to: filledRect)
            if !colored { ctx.setBlendMode(.destinationOut) }
            drawContent(colored ? .white : .black)
            ctx.restoreGState()

            ctx.saveGState()
            ctx.clip(to: emptyRect)
            drawContent(fg(template))
            ctx.restoreGState()
        }
    }

    private static func boltPart(o: Options, template: Bool) -> Part {
        Part(width: boltSize.width) { x, midY in
            let color: NSColor = template ? .black : (o.colorMode == .colorful ? o.tint.color : fg(template))
            color.setFill()
            boltPath(in: NSRect(x: x, y: midY - boltSize.height / 2, width: boltSize.width, height: boltSize.height)).fill()
        }
    }

    // MARK: - Bağlı cihazlar

    private static func devicePart(_ d: DeviceBadge, o: Options, template: Bool) -> [Part] {
        var parts: [Part] = []
        let alpha: CGFloat = d.stale ? 0.45 : 1
        let levelColor: NSColor? = template ? (d.stale ? NSColor.black.withAlphaComponent(alpha) : nil)
            : d.level <= o.criticalLevel ? NSColor.systemRed.withAlphaComponent(alpha)
            : d.level <= o.lowLevel ? NSColor.systemOrange.withAlphaComponent(alpha)
            : d.stale ? NSColor.labelColor.withAlphaComponent(alpha) : nil

        if o.deviceShowIcon, let symbol = NSImage(systemSymbolName: d.symbol, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "iphone", accessibilityDescription: nil) {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: o.boldText ? .semibold : .regular)
            let base = symbol.withSymbolConfiguration(config) ?? symbol
            let size = base.size
            parts.append(Part(width: ceil(size.width), gapAfter: 4) { x, midY in
                let color = levelColor ?? fg(template)
                let tinted = base.withSymbolConfiguration(config.applying(.init(paletteColors: [color]))) ?? base
                tinted.draw(in: NSRect(x: x, y: midY - size.height / 2, width: size.width, height: size.height))
            })
        }
        parts.append(textPart(o.percentFormat.format(d.level), font: textFont(o), color: levelColor ?? fg(template)))
        return parts
    }

    // MARK: - Yardımcılar

    private static func textPart(_ s: String, font: NSFont, color: NSColor) -> Part {
        let size = (s as NSString).size(withAttributes: [.font: font])
        return Part(width: ceil(size.width)) { x, midY in
            (s as NSString).draw(at: NSPoint(x: x, y: midY - size.height / 2),
                                 withAttributes: [.font: font, .foregroundColor: color])
        }
    }

    private static func textFont(_ o: Options) -> NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: o.boldText ? .bold : .medium)
    }

    private static func fg(_ template: Bool) -> NSColor { template ? .black : .labelColor }

    private static func isColored(_ color: NSColor) -> Bool { color != .labelColor && color != .black }

    private static func isAlert(_ level: Int, _ info: BatteryInfo, _ o: Options) -> Bool {
        !info.isPluggedIn && level <= o.lowLevel
    }

    private static func fillColor(level: Int, info: BatteryInfo, options o: Options) -> NSColor {
        switch o.colorMode {
        case .monochrome:
            return .black
        case .smart:
            if info.isCharging { return o.tint.color }
            if !info.isPluggedIn && level <= o.criticalLevel { return .systemRed }
            if !info.isPluggedIn && level <= o.lowLevel { return .systemOrange }
            if info.lowPowerMode { return .systemYellow }
            // Dolu pil stilinde adaptöre bağlıyken (ör. şarj limiti) de renkli kalsın.
            if o.style == .pill && info.isPluggedIn { return o.tint.color }
            return .labelColor
        case .colorful:
            if info.isCharging || info.isPluggedIn { return o.tint.color }
            if level <= o.criticalLevel { return .systemRed }
            if level <= o.lowLevel { return .systemOrange }
            if info.lowPowerMode { return .systemYellow }
            return o.tint.color
        }
    }

    private static func boltPath(in r: NSRect) -> NSBezierPath {
        func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: r.minX + x / 7 * r.width, y: r.minY + y / 12 * r.height)
        }
        let p = NSBezierPath()
        p.move(to: pt(4.8, 12))
        p.line(to: pt(0.3, 5.4))
        p.line(to: pt(3.2, 5.4))
        p.line(to: pt(2.2, 0))
        p.line(to: pt(6.7, 6.8))
        p.line(to: pt(3.8, 6.8))
        p.close()
        return p
    }
}
