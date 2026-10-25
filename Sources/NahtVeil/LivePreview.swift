import AppKit
import SwiftUI

struct LiveScenePreview: NSViewRepresentable {
    let theme: VeilTheme
    let brightness: Double
    let layout: Bool
    func makeNSView(context: Context) -> LivePreviewView { LivePreviewView(theme: theme, brightness: brightness, layout: layout) }
    func updateNSView(_ view: LivePreviewView, context: Context) {
        view.theme = theme; view.brightness = brightness; view.layout = layout; view.needsDisplay = true
    }
}
final class LivePreviewView: NSView {
    var theme: VeilTheme
    var brightness: Double
    var layout: Bool
    private let epoch = ProcessInfo.processInfo.systemUptime
    private var timer: Timer?
    init(theme: VeilTheme, brightness: Double, layout: Bool) {
        self.theme = theme; self.brightness = brightness; self.layout = layout
        super.init(frame: .zero); wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override func viewDidMoveToWindow() {
        timer?.invalidate(); timer = nil
        if window != nil {
            timer = Timer(timeInterval: 1.0 / 12, repeats: true) { [weak self] _ in self?.needsDisplay = true }
            RunLoop.main.add(timer!, forMode: .common)
        }
    }
    override func draw(_ dirtyRect: NSRect) {
        let elapsed = ProcessInfo.processInfo.systemUptime - epoch
        guard layout, let first = NSScreen.screens.first, let context = NSGraphicsContext.current?.cgContext else {
            PixelSceneRenderer.draw(theme: theme, in: bounds, time: elapsed, seed: 11, brightness: brightness); return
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
        context.setStrokeColor(NSColor.white.withAlphaComponent(0.45).cgColor)
        context.setLineWidth(1 / scale)
        for screen in screens { context.stroke(screen.insetBy(dx: 1 / scale, dy: 1 / scale)) }
        context.restoreGState()
    }
    deinit { timer?.invalidate() }
}
