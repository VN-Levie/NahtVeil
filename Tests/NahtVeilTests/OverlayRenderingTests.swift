import XCTest
import AppKit
@testable import NahtVeil

final class OverlayRenderingTests: XCTestCase {
    private func target(_ width: Int, _ height: Int) throws -> CGContext {
        try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    }

    @MainActor
    func testCoverDrawAcrossScenesPreservesContextAndMatchesReference() throws {
        _ = NSApplication.shared
        let controller = AppController()
        let cache = SceneFrames()
        let rect = CGRect(x: 0, y: 0, width: 960, height: 540)
        let view = CoverView(display: rect, world: rect, controller: controller)
        let incoming = NSGraphicsContext(cgContext: try target(960, 540), flipped: false)
        let old = NSGraphicsContext.current
        defer { NSGraphicsContext.current = old }
        for theme in VeilTheme.allCases {
            let expected = try target(960, 540)
            NSGraphicsContext.current = NSGraphicsContext(cgContext: expected, flipped: false)
            PixelSceneRenderer.draw(theme: theme, in: rect, time: 8.3, seed: 11, brightness: 0.65)
            NSGraphicsContext.current = incoming
            let frame = try XCTUnwrap(cache.frame(theme: theme, brightness: 0.65, world: rect.size, time: 8.3))
            view.present(frame, info: nil, brightness: 0.65, date: Date())
            let actual = try target(960, 540)
            try XCTUnwrap(view.layer).render(in: actual)
            XCTAssertTrue(NSGraphicsContext.current === incoming)
            let a = try XCTUnwrap(expected.data).assumingMemoryBound(to: UInt8.self)
            let b = try XCTUnwrap(actual.data).assumingMemoryBound(to: UInt8.self)
            // Allow different 8-bit rounding when compositing the faint light.
            var maxDelta = 0
            for i in 0..<(960 * 540 * 4) { maxDelta = max(maxDelta, abs(Int(a[i]) - Int(b[i]))) }
            XCTAssertLessThanOrEqual(maxDelta, 5, theme.rawValue)
        }
    }

    @MainActor
    func testLightCacheKeepsAnimationAndRespondsToChanges() throws {
        let cache = SceneFrames()
        func get(_ time: Double, brightness: Double = 0.65, size: CGSize = CGSize(width: 3840, height: 1080)) throws -> SceneFrame {
            try XCTUnwrap(cache.frame(theme: .meteorShower, brightness: brightness, world: size, time: time))
        }
        let first = try get(0)
        XCTAssertEqual(first.artwork.width, 1920)
        XCTAssertEqual(first.artwork.height, 540)
        let same = try get(0)
        XCTAssertTrue(first.artwork === same.artwork)
        let moved = try get(0.1)
        XCTAssertFalse(moved.artwork === first.artwork)
        XCTAssertTrue(moved.atmosphere === first.atmosphere)
        let next = try get(0.5)
        XCTAssertFalse(next.atmosphere === first.atmosphere)
        let brighter = try get(0.5, brightness: 0.9)
        XCTAssertFalse(brighter.atmosphere === next.atmosphere)
        let resized = try get(0.5, size: CGSize(width: 720, height: 1080))
        XCTAssertEqual(resized.artwork.width, 720)
        XCTAssertNil(cache.frame(theme: .rainCity, brightness: 0.5, world: .zero, time: 0))
        cache.reset()
        XCTAssertFalse(try get(0).artwork === first.artwork)
    }

    @MainActor
    func testDifferentScreensUseCorrectPartOfOneFrameAndOnlyPrimaryGetsClock() throws {
        _ = NSApplication.shared
        let controller = AppController()
        let world = CGRect(x: -400, y: -240, width: 800, height: 480)
        let frame = try XCTUnwrap(SceneFrames().frame(theme: .moonPond, brightness: 0.8, world: world.size, time: 3))
        let now = Date(timeIntervalSinceReferenceDate: 120)
        func render(_ rect: CGRect, _ showClock: Bool) throws -> Data {
            let view = CoverView(display: rect, world: world, controller: controller)
            let out = try target(Int(rect.width), Int(rect.height))
            view.present(frame, info: showClock ? InfoOverlayConfig() : nil, brightness: 0.8, date: now)
            try XCTUnwrap(view.layer).render(in: out)
            return Data(bytes: try XCTUnwrap(out.data), count: out.bytesPerRow * out.height)
        }
        let combined = try render(world, false)
        for (x, y) in [(0, 0), (400, 240)] {
            let rect = CGRect(x: x - 400, y: y - 240, width: 400, height: 240)
            let crop = try render(rect, false)
            var reference = Data()
            for row in (240-y)..<(480-y) {
                let offset = 4 * (row * 800 + x)
                reference.append(combined[offset..<(offset + 400 * 4)])
            }
            XCTAssertTrue(crop == reference)
            XCTAssertFalse(try render(rect, true) == crop)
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
