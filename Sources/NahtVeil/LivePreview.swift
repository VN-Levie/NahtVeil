import AppKit
import SwiftUI

struct LiveScenePreview: NSViewRepresentable {
    let theme: VeilTheme
    let brightness: Double
    let layout: Bool
    var info = InfoOverlayConfig(showClock: false, showDate: false)
    var framesPerSecond: Int = 12
    /// When set, dragging in the preview moves the clock group up or down.
    var onVerticalChange: ((Double) -> Void)?
    func makeNSView(context: Context) -> LivePreviewView { LivePreviewView(theme: theme, brightness: brightness, layout: layout) }
    func updateNSView(_ view: LivePreviewView, context: Context) {
        let changed = view.theme != theme || view.brightness != brightness || view.layout != layout || view.info != info
        view.theme = theme; view.brightness = brightness; view.layout = layout; view.info = info
        view.onVerticalChange = onVerticalChange
        view.framesPerSecond = framesPerSecond
        if changed {
            view.window?.invalidateCursorRects(for: view)
            view.needsDisplay = true
        }
    }
}
final class LivePreviewView: NSView {
    var theme: VeilTheme
    var brightness: Double
    var layout: Bool
    var info = InfoOverlayConfig(showClock: false, showDate: false)
    var onVerticalChange: ((Double) -> Void)?
    private var grabOffset: CGFloat = 0
    private var dragging = false
    private let epoch = ProcessInfo.processInfo.systemUptime
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    var framesPerSecond = 12 {
        didSet { if framesPerSecond != oldValue { syncAnimation() } }
    }
    var isAnimating: Bool { timer?.isValid == true }
    init(theme: VeilTheme, brightness: Double, layout: Bool) {
        self.theme = theme; self.brightness = brightness; self.layout = layout
        super.init(frame: .zero); wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers.removeAll()
        if let window {
            for name in [NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification,
                         NSWindow.didDeminiaturizeNotification, NSWindow.didBecomeKeyNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.syncAnimation() }
                })
            }
        }
        syncAnimation()
    }
    override func viewDidHide() { super.viewDidHide(); syncAnimation() }
    override func viewDidUnhide() { super.viewDidUnhide(); syncAnimation() }

    private var shouldAnimate: Bool {
        guard let window else { return false }
        return framesPerSecond > 0 && !isHiddenOrHasHiddenAncestor && window.isVisible &&
            !window.isMiniaturized && window.occlusionState.contains(.visible)
    }

    private func syncAnimation() {
        guard shouldAnimate else { timer?.invalidate(); timer = nil; return }
        let interval = 1 / Double(framesPerSecond)
        guard timer?.timeInterval != interval else { return }
        timer?.invalidate()
        let clock = Timer(timeInterval: interval, repeats: true) { [weak self] timer in
            guard let self, self.shouldAnimate else { timer.invalidate(); self?.timer = nil; return }
            self.needsDisplay = true
        }
        clock.tolerance = interval * 0.06
        timer = clock
        RunLoop.main.add(clock, forMode: .common)
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let elapsed = ProcessInfo.processInfo.systemUptime - epoch
        guard layout, let first = NSScreen.screens.first, let context = NSGraphicsContext.current?.cgContext else {
            PixelSceneRenderer.draw(theme: theme, in: bounds, time: elapsed, seed: 11, brightness: brightness)
            InfoOverlayRenderer.draw(info, in: bounds, brightness: brightness); return
        }
        NSColor(calibratedWhite: 0.035, alpha: 1).setFill(); bounds.fill()
        let screens = NSScreen.screens.map(\.frame)
        let world = screens.dropFirst().reduce(first.frame) { $0.union($1) }
        let scale = min(max(1, bounds.width - 36) / world.width, max(1, bounds.height - 36) / world.height)
        context.saveGState()
        context.translateBy(x: (bounds.width - world.width * scale) / 2, y: (bounds.height - world.height * scale) / 2)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -world.minX, y: -world.minY)
        context.saveGState()
        context.addRects(screens); context.clip()
        PixelSceneRenderer.draw(theme: theme, in: world, time: elapsed, seed: 11, brightness: brightness)
        context.restoreGState()
        if let primary = screens.first { InfoOverlayRenderer.draw(info, in: primary, brightness: brightness) }
        context.setStrokeColor(NSColor.white.withAlphaComponent(0.45).cgColor)
        context.setLineWidth(1 / scale)
        for screen in screens { context.stroke(screen.insetBy(dx: 1 / scale, dy: 1 / scale)) }
        context.restoreGState()
    }
    private var canDrag: Bool { onVerticalChange != nil && !layout && !info.isEmpty }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { canDrag }
    override func resetCursorRects() {
        guard canDrag, let frame = InfoOverlayRenderer.groupFrame(info, in: bounds) else { return }
        addCursorRect(frame.insetBy(dx: -12, dy: -12), cursor: .openHand)
    }
    override func mouseDown(with event: NSEvent) {
        guard canDrag, let frame = InfoOverlayRenderer.groupFrame(info, in: bounds) else { return super.mouseDown(with: event) }
        let point = convert(event.locationInWindow, from: nil)
        grabOffset = frame.insetBy(dx: -12, dy: -12).contains(point) ? frame.midY - point.y : 0
        dragging = true; NSCursor.closedHand.push()
        moveGroup(to: point.y)
    }
    override func mouseDragged(with event: NSEvent) {
        guard dragging else { return }
        moveGroup(to: convert(event.locationInWindow, from: nil).y)
    }
    override func mouseUp(with event: NSEvent) {
        guard dragging else { return }
        dragging = false; NSCursor.pop(); window?.invalidateCursorRects(for: self)
    }
    private func moveGroup(to y: CGFloat) {
        var value = InfoOverlayRenderer.vertical(forCenterY: y + grabOffset, info, in: bounds)
        for snap in [0.0, 0.5, 1.0] where abs(value - snap) < 0.03 { value = snap }
        info.vertical = value; needsDisplay = true
        onVerticalChange?(value)
    }
    deinit {
        timer?.invalidate()
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
    }
}
