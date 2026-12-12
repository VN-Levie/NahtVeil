import AppKit
import QuartzCore
import IOKit.pwr_mgt

final class AwakeLease {
    private(set) var ids: [IOPMAssertionID] = []
    @discardableResult func acquire() -> Bool {
        release()
        for kind in [kIOPMAssertionTypePreventUserIdleDisplaySleep, kIOPMAssertionTypePreventUserIdleSystemSleep] {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(kind as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn), "NahtVeil overlay playback" as CFString, &id)
            if result == kIOReturnSuccess { ids.append(id) }
        }
        return ids.count == 2
    }
    func release() { ids.forEach { IOPMAssertionRelease($0) }; ids.removeAll() }
    deinit { release() }
}

final class CoverWindow: NSWindow {
    weak var controller: AppController?
    var isPrimary = false
    /// Only the primary cover takes keyboard focus; clicks elsewhere must not move Touch ID.
    override var canBecomeKey: Bool { isPrimary }
    override var canBecomeMain: Bool { false }
    override func keyDown(with event: NSEvent) { controller?.handleCoverKey(event) }
    override func keyUp(with event: NSEvent) {}
    override func flagsChanged(with event: NSEvent) {}
}

/// Only the clock group needs a Retina surface. Its value changes at most
/// once a second, independently of the scene's animation cadence.
private final class CoverInfo {
    let layer = CALayer()
    private var config: InfoOverlayConfig?
    private var brightness = 0.0
    private var displayBounds = CGRect.zero
    private var tick: TimeInterval?

    func update(_ value: InfoOverlayConfig, in rect: CGRect, brightness: Double, date: Date, scale: CGFloat) {
        let seconds = value.showClock && (value.showSeconds || value.clockStyle == .analog)
        let tick = floor(date.timeIntervalSinceReferenceDate / (seconds ? 1 : 60))
        guard value != config || brightness != self.brightness || rect != displayBounds ||
              tick != self.tick || scale != layer.contentsScale else { return }
        guard let group = InfoOverlayRenderer.groupFrame(value, in: rect, date: date) else {
            layer.contents = nil
            config = nil
            return
        }
        let padding = max(8, min(rect.height, rect.width / 1.6) * 0.06)
        let frame = group.insetBy(dx: -padding, dy: -padding).integral.intersection(rect)
        guard !frame.isEmpty, let bitmap = CGContext(data: nil, width: Int(ceil(frame.width * scale)),
            height: Int(ceil(frame.height * scale)), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue |
                CGImageAlphaInfo.premultipliedFirst.rawValue) else { return }
        bitmap.scaleBy(x: scale, y: scale)
        bitmap.translateBy(x: -frame.minX, y: -frame.minY)
        let previous = NSGraphicsContext.current
        defer { NSGraphicsContext.current = previous }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmap, flipped: false)
        InfoOverlayRenderer.draw(value, in: rect, date: date, brightness: brightness)
        guard let image = bitmap.makeImage() else { return }
        layer.frame = frame
        layer.contentsScale = scale
        layer.contents = image
        config = value
        self.brightness = brightness
        self.tick = tick
        displayBounds = rect
    }
}

final class CoverView: NSView {
    weak var controller: AppController?
    let displayFrame: NSRect
    let worldFrame: NSRect
    private let artwork = CALayer()
    private let atmosphere = CALayer()
    private var info: CoverInfo?
    init(display: NSRect, world: NSRect, controller: AppController) {
        displayFrame = display; worldFrame = world; self.controller = controller
        super.init(frame: NSRect(origin: .zero, size: display.size))
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.masksToBounds = true
        artwork.zPosition = -3
        atmosphere.zPosition = -2
        for plane in [artwork, atmosphere] {
            plane.frame = world.offsetBy(dx: -display.minX, dy: -display.minY)
            plane.contentsGravity = .resize
            plane.magnificationFilter = .nearest
            plane.minificationFilter = .nearest
            layer?.addSublayer(plane)
        }
        setAccessibilityElement(true); setAccessibilityRole(.group)
        setAccessibilityLabel("NahtVeil overlay active")
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    func present(_ frame: SceneFrame, info config: InfoOverlayConfig?, brightness: Double, date: Date) {
        artwork.contents = frame.artwork
        if (atmosphere.contents as AnyObject?) !== frame.atmosphere {
            atmosphere.contents = frame.atmosphere
        }
        guard let config, !config.isEmpty else {
            info?.layer.removeFromSuperlayer()
            info = nil
            return
        }
        if info == nil {
            let group = CoverInfo()
            group.layer.zPosition = -1
            layer?.addSublayer(group.layer)
            info = group
        }
        info?.update(config, in: bounds, brightness: brightness, date: date, scale: window?.backingScaleFactor ?? 1)
    }
    override func keyDown(with event: NSEvent) { controller?.handleCoverKey(event) }
    override func keyUp(with event: NSEvent) {}
    override func flagsChanged(with event: NSEvent) {}
    override func mouseDown(with event: NSEvent) { controller?.recordBlockedInput() }
    override func rightMouseDown(with event: NSEvent) { controller?.recordBlockedInput() }
    override func otherMouseDown(with event: NSEvent) { controller?.recordBlockedInput() }
    override func mouseDragged(with event: NSEvent) { controller?.recordBlockedInput() }
    override func scrollWheel(with event: NSEvent) { controller?.recordBlockedInput() }
    override func magnify(with event: NSEvent) {}
    override func rotate(with event: NSEvent) {}
}
