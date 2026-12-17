import AppKit
import SwiftUI

/// `Amper --snapshot <klasör>`: menü çubuğu ikonlarını ve paneli PNG olarak kaydeder
/// (README ekran görüntüleri ve görsel kontrol için).
@MainActor
enum Snapshot {
    static func run(outputDir: String) {
        let dir = URL(fileURLWithPath: outputDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        var info = BatteryMonitor.read()
        if !info.hasBattery { info.hasBattery = true; info.level = 76 }

        // 1) Menü çubuğu ikon tablosu: her stil × renk modu × durum, açık ve koyu
        for dark in [false, true] {
            let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
            let states: [(Int, Bool, Bool)] = [(info.level, info.isCharging, info.isPluggedIn), (64, true, true), (17, false, false), (6, false, false), (100, false, true)]
            let rowH: CGFloat = 26, colW: CGFloat = 80, labelW: CGFloat = 0
            var rows: [(IconStyle, ColorMode)] = []
            for style in IconStyle.allCases { for mode in ColorMode.allCases { rows.append((style, mode)) } }
            let size = NSSize(width: labelW + colW * CGFloat(states.count) + 16, height: rowH * CGFloat(rows.count) + 16)

            let rep = bitmap(size: size, scale: 3)
            appearance.performAsCurrentDrawingAppearance {
                draw(into: rep, size: size) {
                    (dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.93, alpha: 1)).setFill()
                    NSRect(origin: .zero, size: size).fill()
                    for (r, row) in rows.enumerated() {
                        let s = AppSettings()
                        for (c, st) in states.enumerated() {
                            var i = info
                            i.level = st.0; i.isCharging = st.1; i.isPluggedIn = st.2
                            i.timeToFull = st.1 ? 75 : nil
                            i.timeToEmpty = st.2 ? nil : 190
                            var o = MenuBarIconRenderer.options(from: s)
                            o.style = row.0; o.colorMode = row.1
                            let img = MenuBarIconRenderer.image(info: i, options: o)
                            let y = size.height - 8 - rowH * CGFloat(r + 1) + (rowH - img.size.height) / 2
                            let x = 8 + labelW + colW * CGFloat(c) + (colW - img.size.width) / 2
                            if img.isTemplate {
                                // Şablon görüntüyü menü çubuğu gibi metin rengine boya.
                                let tinted = NSImage(size: img.size, flipped: false) { rect in
                                    img.draw(in: rect)
                                    NSColor.labelColor.set()
                                    rect.fill(using: .sourceAtop)
                                    return true
                                }
                                tinted.draw(at: NSPoint(x: x, y: y), from: .zero, operation: .sourceOver, fraction: 1)
                            } else {
                                img.draw(at: NSPoint(x: x, y: y), from: .zero, operation: .sourceOver, fraction: 1)
                            }
                        }
                    }
                }
            }
            write(rep, to: dir.appendingPathComponent("menubar-\(dark ? "dark" : "light").png"))
        }

        // 2) Panel görünümü
        let monitor = BatteryMonitor()
        monitor.refresh()
        let history = HistoryStore()
        history.record(monitor.info)
        for dark in [false, true] {
            let view = PopoverView(monitor: monitor, history: history, openSettings: {}, quit: {})
                .background(Color(nsColor: .windowBackgroundColor))
                .environment(\.colorScheme, dark ? .dark : .light)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let cg = renderer.cgImage {
                write(NSBitmapImageRep(cgImage: cg), to: dir.appendingPathComponent("popover-\(dark ? "dark" : "light").png"))
            }
        }
        print("Anlık görüntüler kaydedildi: \(dir.path)")
    }

    private static func bitmap(size: NSSize, scale: CGFloat) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        return rep
    }

    private static func draw(into rep: NSBitmapImageRep, size: NSSize, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        body()
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func write(_ rep: NSBitmapImageRep, to url: URL) {
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
