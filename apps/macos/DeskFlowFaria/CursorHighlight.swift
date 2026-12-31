import AppKit
import CoreGraphics

var delegateGlobal: AppDelegate?

func tapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    switch type {
    case .keyDown, .keyUp:
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        // Ctrl esquerdo (59) e direito (62): mostra o anel enquanto segurar.
        if keyCode == 59 || keyCode == 62 {
            DispatchQueue.main.async {
                if type == .keyDown { delegateGlobal?.showRing() }
                else { delegateGlobal?.hideRing() }
            }
        }
    case .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown:
        // Mexeu no mouse/trackpad local: mostra o anel (some após 2s parado).
        DispatchQueue.main.async { delegateGlobal?.showRingTemporario() }
    default:
        break
    }
    return Unmanaged.passUnretained(event)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var tap: CFMachPort?
    var runLoopSource: CFRunLoopSource?
    var ringWindow: NSWindow?
    var timer: Timer?
    var hideTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        startTap()
    }

    func startTap() {
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.mouseMoved.rawValue)
            | (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.rightMouseDown.rawValue)
            | (1 << CGEventType.otherMouseDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: tapCallback,
            userInfo: nil
        ) else {
            FileHandle.standardError.write(Data("CursorHighlight: falha ao criar event tap (falta Acessibilidade?)\n".utf8))
            return
        }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .defaultMode)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func showRing() {
        if ringWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 120, height: 120),
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            win.isOpaque = false
            win.backgroundColor = .clear
            win.hasShadow = false
            win.ignoresMouseEvents = true
            win.level = .screenSaver
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            let view = RingView(frame: win.contentView!.bounds)
            win.contentView = view
            ringWindow = win
        }
        guard let win = ringWindow else { return }
        win.orderFrontRegardless()
        startFollowing()
    }

    /// Mostra o anel por 2 segundos (movimento local do mouse/trackpad).
    func showRingTemporario() {
        showRing()
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
            self?.hideRing()
        }
    }

    func hideRing() {
        ringWindow?.orderOut(nil)
        timer?.invalidate()
        timer = nil
        hideTimer?.invalidate()
        hideTimer = nil
    }

    func startFollowing() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.updateRingPosition()
        }
        updateRingPosition()
    }

    func updateRingPosition() {
        guard let win = ringWindow else { return }
        let mouse = NSEvent.mouseLocation
        // NSWindow usa coordenadas com origem no canto inferior esquerdo.
        win.setFrameOrigin(NSPoint(x: mouse.x - 60, y: mouse.y - 60))
    }
}

final class RingView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius: CGFloat = 52
        let path = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius,
                                             width: radius * 2, height: radius * 2))
        NSColor.systemYellow.setStroke()
        path.lineWidth = 6
        path.stroke()
        // Anel interno menor
        let inner = NSBezierPath(ovalIn: NSRect(x: center.x - 18, y: center.y - 18,
                                                width: 36, height: 36))
        NSColor.systemYellow.setStroke()
        inner.lineWidth = 3
        inner.stroke()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
delegateGlobal = delegate
app.delegate = delegate
app.run()
