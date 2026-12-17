// Amper uygulama ikonunu çizer: swift scripts/make-icon.swift <çıktı.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Arka plan: macOS ikon ızgarasına uygun yuvarlatılmış kare, amber → turuncu
let inset: CGFloat = 100
let tile = NSRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSColor.black.setFill()
tilePath.fill()
NSGraphicsContext.restoreGraphicsState()

NSGradient(colors: [
    NSColor(calibratedRed: 1.00, green: 0.78, blue: 0.20, alpha: 1),
    NSColor(calibratedRed: 0.98, green: 0.45, blue: 0.10, alpha: 1),
])!.draw(in: tilePath, angle: -90)

// Hafif parlama
NSGraphicsContext.saveGraphicsState()
tilePath.addClip()
NSGradient(colors: [NSColor.white.withAlphaComponent(0.28), NSColor.white.withAlphaComponent(0)])!
    .draw(in: NSRect(x: tile.minX, y: tile.midY, width: tile.width, height: tile.height / 2), angle: -90)
NSGraphicsContext.restoreGraphicsState()

// Yatay pil gövdesi
let body = NSRect(x: 230, y: 375, width: 520, height: 274)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 70, yRadius: 70)
NSColor.white.setFill()
bodyPath.fill()
let nub = NSRect(x: body.maxX + 18, y: body.midY - 55, width: 40, height: 110)
NSBezierPath(roundedRect: nub, xRadius: 18, yRadius: 18).fill()

// İç dolgu (koyu)
let inner = body.insetBy(dx: 34, dy: 34)
NSColor(calibratedRed: 0.20, green: 0.10, blue: 0.02, alpha: 1).setFill()
NSBezierPath(roundedRect: inner, xRadius: 40, yRadius: 40).fill()
let level = NSRect(x: inner.minX + 18, y: inner.minY + 18, width: (inner.width - 36) * 0.72, height: inner.height - 36)
NSGradient(colors: [
    NSColor(calibratedRed: 0.45, green: 0.95, blue: 0.45, alpha: 1),
    NSColor(calibratedRed: 0.15, green: 0.75, blue: 0.35, alpha: 1),
])!.draw(in: NSBezierPath(roundedRect: level, xRadius: 26, yRadius: 26), angle: -90)

// Şimşek
func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: 490 + (x - 0.5) * 260, y: 512 + (y - 0.5) * 420) }
let bolt = NSBezierPath()
bolt.move(to: p(0.68, 1.00))
bolt.line(to: p(0.05, 0.43))
bolt.line(to: p(0.45, 0.43))
bolt.line(to: p(0.32, 0.00))
bolt.line(to: p(0.95, 0.58))
bolt.line(to: p(0.55, 0.58))
bolt.close()
bolt.lineJoinStyle = .round
NSColor(calibratedRed: 0.20, green: 0.10, blue: 0.02, alpha: 1).setStroke()
bolt.lineWidth = 26
bolt.stroke()
NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.25, alpha: 1).setFill()
bolt.fill()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("ikon yazıldı: \(out)")
