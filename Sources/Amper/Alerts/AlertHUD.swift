import AppKit
import SwiftUI

/// Ekranda beliren büyük uyarılar: ekranın ortasında, üstünde veya sağ üst köşede.
@MainActor
enum ScreenAlert {
    private static var panel: NSPanel?
    private static var dismissTask: Task<Void, Never>?

    static func show(_ alert: AlertManager.Alert, at position: ScreenPosition, duration: TimeInterval) {
        guard position != .none else { return }
        dismiss(animated: false)

        let close = { dismiss(animated: true) }
        let root: AnyView = switch position {
        case .center: AnyView(CenterAlertView(alert: alert, close: close))
        default: AnyView(BannerAlertView(alert: alert, compact: position == .topRight, close: close))
        }
        let hosting = NSHostingView(rootView: root)
        let size = hosting.fittingSize

        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false

        let screen = NSScreen.main ?? NSScreen.screens.first!
        let frame = screen.visibleFrame
        let origin: NSPoint = switch position {
        case .center: NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2)
        case .topRight: NSPoint(x: frame.maxX - size.width - 8, y: frame.maxY - size.height - 4)
        default: NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 10)
        }
        panel.setFrameOrigin(origin)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.25; panel.animator().alphaValue = 1 }
        self.panel = panel

        dismissTask = Task {
            try? await Task.sleep(for: .seconds(duration))
            if !Task.isCancelled { dismiss(animated: true) }
        }
    }

    static func dismiss(animated: Bool) {
        dismissTask?.cancel()
        guard let panel else { return }
        self.panel = nil
        if animated {
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; panel.animator().alphaValue = 0 },
                                                completionHandler: { panel.orderOut(nil) })
        } else {
            panel.orderOut(nil)
        }
    }
}

/// Ekranın ortasında, ses/parlaklık göstergesi gibi büyük kare uyarı.
private struct CenterAlertView: View {
    let alert: AlertManager.Alert
    var close: () -> Void
    @State private var appear = false

    var body: some View {
        let tint = Color(nsColor: alert.tint)
        VStack(spacing: 14) {
            Image(systemName: alert.symbol)
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(tint)
                .symbolEffect(.pulse, options: .repeating)
                .frame(height: 76)
            if let big = alert.big {
                Text(big)
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .monospacedDigit()
            }
            VStack(spacing: 4) {
                Text(alert.title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(alert.body)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(28)
        .frame(width: 300)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(tint.opacity(0.5), lineWidth: 2))
        .shadow(color: tint.opacity(0.35), radius: 30)
        .padding(30)
        .scaleEffect(appear ? 1 : 0.85)
        .onAppear { withAnimation(.spring(duration: 0.35, bounce: 0.3)) { appear = true } }
        .onTapGesture(perform: close)
    }
}

/// Ekranın üstünde veya sağ üst köşede şerit uyarı.
private struct BannerAlertView: View {
    let alert: AlertManager.Alert
    let compact: Bool
    var close: () -> Void

    var body: some View {
        let tint = Color(nsColor: alert.tint)
        HStack(spacing: 14) {
            Image(systemName: alert.symbol)
                .font(.system(size: compact ? 20 : 26, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: compact ? 42 : 52, height: compact ? 42 : 52)
                .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(alert.title)
                        .font(.system(size: compact ? 14 : 16, weight: .bold, design: .rounded))
                    if let big = alert.big {
                        Text(big)
                            .font(.system(size: compact ? 14 : 16, weight: .bold, design: .rounded))
                            .foregroundStyle(tint)
                    }
                }
                Text(alert.body)
                    .font(.system(size: compact ? 12 : 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: compact ? 230 : 290, alignment: .leading)
            Button(action: close) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(compact ? 12 : 16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(tint.opacity(0.45), lineWidth: 1.5))
        .padding(8)
        .onTapGesture(perform: close)
    }
}

/// Tüm ekranların kenarlarında nabız gibi atan renkli parlama.
@MainActor
enum BorderGlow {
    private static var windows: [NSWindow] = []
    private static var dismissTask: Task<Void, Never>?

    static func show(color: NSColor, duration: TimeInterval) {
        dismiss()
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.ignoresMouseEvents = true
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.hasShadow = false
            window.contentView = NSHostingView(rootView: GlowView(color: Color(nsColor: color)))
            window.setFrame(screen.frame, display: true)
            window.alphaValue = 0
            window.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.3; window.animator().alphaValue = 1 }
            windows.append(window)
        }
        dismissTask = Task {
            try? await Task.sleep(for: .seconds(duration))
            if !Task.isCancelled { dismiss(animated: true) }
        }
    }

    static func dismiss(animated: Bool = false) {
        dismissTask?.cancel()
        let old = windows
        windows = []
        for w in old {
            if animated {
                NSAnimationContext.runAnimationGroup({ $0.duration = 0.5; w.animator().alphaValue = 0 },
                                                    completionHandler: { w.orderOut(nil) })
            } else {
                w.orderOut(nil)
            }
        }
    }
}

private struct GlowView: View {
    let color: Color
    @State private var bright = false

    var body: some View {
        ZStack {
            Rectangle()
                .strokeBorder(color, lineWidth: 26)
                .blur(radius: 26)
            Rectangle()
                .strokeBorder(color.opacity(0.9), lineWidth: 5)
                .blur(radius: 4)
        }
        .opacity(bright ? 1 : 0.35)
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { bright = true }
        }
    }
}
