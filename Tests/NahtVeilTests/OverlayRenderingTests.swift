import XCTest
import AppKit
@testable import NahtVeil

final class OverlayRenderingTests: XCTestCase {
    @MainActor
    func testCoverDrawAcrossScenesPreservesTheCallerGraphicsContext() throws {
        _ = NSApplication.shared
        let controller = AppController()
        let world = NSRect(x: -1920, y: -1117, width: 3840, height: 2197)
        let displays = [NSRect(x: 0, y: 0, width: 1920, height: 1080),
                        NSRect(x: -1920, y: 0, width: 1920, height: 1080),
                        NSRect(x: 0, y: -1117, width: 1728, height: 1117)]
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1920, pixelsHigh: 1117,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0))
        let incoming = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: bitmap))
        let old = NSGraphicsContext.current
        defer { NSGraphicsContext.current = old }
        NSGraphicsContext.current = incoming
        for theme in VeilTheme.allCases {
            controller.theme = theme
            for display in displays {
                let view = CoverView(display: display, world: world, controller: controller)
                for _ in 0..<3 { view.draw(view.bounds) }
                XCTAssertTrue(NSGraphicsContext.current === incoming, "Caller context changed for \(theme)")
            }
        }
    }
    func testAwakeLeaseReleasesEveryAcquiredAssertion() throws {
        let lease = AwakeLease()
        guard lease.acquire() else { throw XCTSkip("IOKit power assertions unavailable on this host") }
        XCTAssertEqual(lease.ids.count, 2)
        lease.release()
        XCTAssertTrue(lease.ids.isEmpty)
        lease.release()
        XCTAssertTrue(lease.ids.isEmpty)
    }
}
