import AppKit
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

final class CoverView: NSView {
    weak var controller: AppController?
    let displayFrame: NSRect
    let worldFrame: NSRect
    init(display: NSRect, world: NSRect, controller: AppController) {
        displayFrame = display; worldFrame = world; self.controller = controller
        super.init(frame: NSRect(origin: .zero, size: display.size))
        wantsLayer = true; layer?.backgroundColor = NSColor.black.cgColor
        setAccessibilityElement(true); setAccessibilityRole(.group)
        setAccessibilityLabel("NahtVeil overlay active")
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let controller else { return }
        NSColor.black.setFill(); bounds.fill()
        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: worldFrame.minX - displayFrame.minX, yBy: worldFrame.minY - displayFrame.minY)
        transform.concat()
        if let image = controller.sceneFrame(worldSize: worldFrame.size), let context = NSGraphicsContext.current?.cgContext {
            context.interpolationQuality = .none
            context.draw(image, in: NSRect(origin: .zero, size: worldFrame.size))
        }
        NSGraphicsContext.restoreGraphicsState()
        if controller.showsInfo(in: window) {
            InfoOverlayRenderer.draw(controller.infoOverlay, in: bounds, brightness: controller.brightness)
        }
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
