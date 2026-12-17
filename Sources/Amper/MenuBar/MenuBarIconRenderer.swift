import AppKit

/// Menü çubuğu için özel pil ikonu çizer.
///
/// Görüntü bir çizim bloğuyla oluşturulur; böylece AppKit her çizimde
/// menü çubuğunun o anki görünümüne (açık/koyu) göre renkleri çözer.
enum MenuBarIconRenderer {
    struct Options {
        var style: IconStyle
        var colorMode: ColorMode
        var showBolt: Bool
        var showTime: Bool
        var hidePercentWhenFull: Bool
        var lowLevel: Int
        var criticalLevel: Int
    }

    @MainActor static func options(from s: AppSettings) -> Options {
        Options(style: s.iconStyle, colorMode: s.colorMode, showBolt: s.showChargingBolt,
                showTime: s.showTimeRemaining, hidePercentWhenFull: s.hidePercentWhenFull,
                lowLevel: s.lowLevel, criticalLevel: s.criticalLevel)
    }

    private static let height: CGFloat = 18
    private static let bodySize = NSSize(width: 28, height: 13)
    private static let boltSize = NSSize(width: 7, height: 11)
    private static let spacing: CGFloat = 3

    static func image(info: BatteryInfo, options o: Options) -> NSImage {
        guard info.hasBattery else {
            let img = NSImage(systemSymbolName: "powerplug.fill", accessibilityDescription: "Güç adaptörü")!
            img.isTemplate = true
            return img
        }

        let template = o.colorMode == .monochrome
        let level = max(0, min(100, info.level))
        let full = level >= 100 && info.isPluggedIn
        let percentHidden = o.hidePercentWhenFull && full
        let showBolt = o.showBolt && (info.isCharging || info.isPluggedIn)

        let drawBattery = o.style != .percentOnly
        let insideText = o.style == .percentInside && !percentHidden
        let besideText = (o.style == .percentBeside || o.style == .percentOnly) && !percentHidden

        let insideFont = NSFont.monospacedDigitSystemFont(ofSize: level == 100 ? 9 : 10, weight: .bold)
        let insideString = "\(level)"
        let besideFont = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)

        let percentString = "\(level)%"
        let besideSize = besideText ? (percentString as NSString).size(withAttributes: [.font: besideFont]) : .zero

        let minutes = info.isCharging ? info.timeToFull : info.timeToEmpty
        let timeString = (o.showTime && minutes != nil) ? Format.shortDuration(minutes!) : nil
        let timeSize = timeString.map { ($0 as NSString).size(withAttributes: [.font: timeFont]) } ?? .zero

        // Toplam genişlik
        var parts: [CGFloat] = []
        if besideText && o.style == .percentOnly { parts.append(ceil(besideSize.width)) }
        if drawBattery { parts.append(bodySize.width + 2.5) } // +uç
        if showBolt { parts.append(boltSize.width) }
        if besideText && o.style == .percentBeside { parts.append(ceil(besideSize.width)) }
        if timeString != nil { parts.append(ceil(timeSize.width)) }
        let width = max(1, parts.reduce(0, +) + spacing * CGFloat(max(0, parts.count - 1)))

        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            let fg: NSColor = template ? .black : .labelColor
            let dim = fg.withAlphaComponent(0.45)
            let fill = fillColor(level: level, info: info, options: o)
            let midY = height / 2
            var x: CGFloat = 0

            func drawText(_ s: String, font: NSFont, color: NSColor, size: NSSize) {
                let p = NSPoint(x: x, y: midY - size.height / 2)
                (s as NSString).draw(at: p, withAttributes: [.font: font, .foregroundColor: color])
                x += ceil(size.width) + spacing
            }

            if besideText && o.style == .percentOnly {
                drawText(percentString, font: besideFont, color: (o.colorMode == .colorful || isAlert(level, info, o)) && !template ? fill : fg, size: besideSize)
            }

            if drawBattery {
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

                if insideText, let ctx = NSGraphicsContext.current?.cgContext {
                    let attrs: [NSAttributedString.Key: Any] = [.font: insideFont]
                    let size = (insideString as NSString).size(withAttributes: attrs)
                    let p = NSPoint(x: body.midX - size.width / 2, y: body.midY - size.height / 2 + 0.25)

                    // Dolu kısımda metni oyarak (arka plan görünsün) çiz.
                    ctx.saveGState()
                    ctx.clip(to: fillRect)
                    ctx.setBlendMode(.destinationOut)
                    (insideString as NSString).draw(at: p, withAttributes: attrs.merging([.foregroundColor: NSColor.black]) { $1 })
                    ctx.restoreGState()

                    // Boş kısımda metni normal renkte çiz.
                    ctx.saveGState()
                    ctx.clip(to: NSRect(x: fillRect.maxX, y: body.minY, width: body.maxX - fillRect.maxX, height: body.height))
                    (insideString as NSString).draw(at: p, withAttributes: attrs.merging([.foregroundColor: fg]) { $1 })
                    ctx.restoreGState()
                }
                x += bodySize.width + 2.5 + spacing
            }

            if showBolt {
                let r = NSRect(x: x, y: midY - boltSize.height / 2, width: boltSize.width, height: boltSize.height)
                let boltColor: NSColor = template ? .black : (o.colorMode == .colorful ? .systemGreen : fg)
                boltColor.setFill()
                boltPath(in: r).fill()
                x += boltSize.width + spacing
            }

            if besideText && o.style == .percentBeside {
                drawText(percentString, font: besideFont, color: fg, size: besideSize)
            }

            if let timeString {
                drawText(timeString, font: timeFont, color: fg.withAlphaComponent(0.75), size: timeSize)
            }
            return true
        }
        image.isTemplate = template
        image.accessibilityDescription = "Pil %\(level)"
        return image
    }

    private static func isAlert(_ level: Int, _ info: BatteryInfo, _ o: Options) -> Bool {
        !info.isPluggedIn && level <= o.lowLevel
    }

    private static func fillColor(level: Int, info: BatteryInfo, options o: Options) -> NSColor {
        let fg: NSColor = .labelColor
        switch o.colorMode {
        case .monochrome:
            return .black
        case .smart:
            if info.isCharging { return .systemGreen }
            if !info.isPluggedIn && level <= o.criticalLevel { return .systemRed }
            if !info.isPluggedIn && level <= o.lowLevel { return .systemOrange }
            if info.lowPowerMode { return .systemYellow }
            return fg
        case .colorful:
            if info.isCharging || info.isPluggedIn { return .systemGreen }
            if level <= o.criticalLevel { return .systemRed }
            if level <= o.lowLevel { return .systemOrange }
            if info.lowPowerMode { return .systemYellow }
            return .systemGreen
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
