import XCTest
import AppKit
@testable import NahtVeil

final class InfoOverlayTests: XCTestCase {
    private func date(_ hour: Int, _ minute: Int, _ second: Int) -> Date {
        var c = DateComponents(); c.year = 2026; c.month = 11; c.day = 6; c.hour = hour; c.minute = minute; c.second = second
        return Calendar.current.date(from: c)!
    }
    func testTwentyFourHourTime() {
        var config = InfoOverlayConfig()
        XCTAssertEqual(InfoOverlayRenderer.timeText(config, date: date(9, 5, 7)).time, "09:05")
        config.showSeconds = true
        let parts = InfoOverlayRenderer.timeText(config, date: date(21, 47, 3))
        XCTAssertEqual(parts.time, "21:47:03"); XCTAssertNil(parts.suffix)
    }
    func testTwelveHourTimeUsesLanguageSymbols() {
        var config = InfoOverlayConfig(use24Hour: false)
        XCTAssertEqual(InfoOverlayRenderer.timeText(config, date: date(0, 15, 0)).time, "12:15")
        XCTAssertEqual(InfoOverlayRenderer.timeText(config, date: date(0, 15, 0)).suffix, "AM")
        XCTAssertEqual(InfoOverlayRenderer.timeText(config, date: date(13, 2, 0)).time, "1:02")
        XCTAssertEqual(InfoOverlayRenderer.timeText(config, date: date(13, 2, 0)).suffix, "PM")
        config.language = .vietnamese
        XCTAssertEqual(InfoOverlayRenderer.timeText(config, date: date(13, 2, 0)).suffix, "CH")
    }
    func testNumericDateFollowsLanguage() {
        let d = date(10, 0, 0)
        XCTAssertEqual(InfoOverlayRenderer.dateText(InfoOverlayConfig(dateStyle: .numeric, language: .vietnamese), date: d), "06/11/2026")
        XCTAssertEqual(InfoOverlayRenderer.dateText(InfoOverlayConfig(dateStyle: .numeric, language: .english), date: d), "11/06/2026")
    }
    func testEmptyMessageIsNotShown() {
        let config = InfoOverlayConfig(showClock: false, showDate: false, showMessage: true, message: "  \n ")
        XCTAssertTrue(config.isEmpty)
    }
    func testEveryDateStyleFormats() {
        let d = date(10, 0, 0)
        var seen = Set<String>()
        for style in DateDisplayStyle.allCases {
            let text = InfoOverlayRenderer.dateText(InfoOverlayConfig(dateStyle: style, language: .vietnamese), date: d)
            XCTAssertFalse(text.isEmpty); seen.insert(text)
        }
        XCTAssertEqual(seen.count, DateDisplayStyle.allCases.count, "Each date style should look different")
        XCTAssertEqual(InfoOverlayRenderer.dateText(InfoOverlayConfig(dateStyle: .iso), date: d), "2026-11-06")
        XCTAssertEqual(InfoOverlayRenderer.dateText(InfoOverlayConfig(dateStyle: .dotted), date: d), "06.11.2026")
    }
    func testVerticalPositionStaysInsideDisplayAndAboveTouchID() throws {
        let rect = NSRect(x: 0, y: 0, width: 1920, height: 1080)
        let now = date(10, 0, 0)
        var config = InfoOverlayConfig(showMessage: true, message: "Hi", bottomReserve: 0.3)
        config.vertical = 0
        let low = try XCTUnwrap(InfoOverlayRenderer.groupFrame(config, in: rect, date: now))
        XCTAssertGreaterThanOrEqual(low.minY, 1080 * 0.3 - 0.5)
        config.vertical = 1
        let high = try XCTUnwrap(InfoOverlayRenderer.groupFrame(config, in: rect, date: now))
        XCTAssertLessThanOrEqual(high.maxY, rect.maxY)
        XCTAssertGreaterThan(high.minY, low.minY)
        // Dragging to a centre position round-trips.
        config.vertical = 0.37
        let mid = try XCTUnwrap(InfoOverlayRenderer.groupFrame(config, in: rect, date: now))
        XCTAssertEqual(InfoOverlayRenderer.vertical(forCenterY: mid.midY, config, in: rect, date: now), 0.37, accuracy: 0.001)
    }
    func testHorizontalAlignment() throws {
        let rect = NSRect(x: 0, y: 0, width: 1920, height: 1080)
        let left = try XCTUnwrap(InfoOverlayRenderer.groupFrame(InfoOverlayConfig(alignment: .left), in: rect))
        let right = try XCTUnwrap(InfoOverlayRenderer.groupFrame(InfoOverlayConfig(alignment: .right), in: rect))
        let center = try XCTUnwrap(InfoOverlayRenderer.groupFrame(InfoOverlayConfig(alignment: .center), in: rect))
        XCTAssertLessThan(left.midX, center.midX); XCTAssertGreaterThan(right.midX, center.midX)
        XCTAssertEqual(center.midX, rect.midX, accuracy: 1)
        XCTAssertGreaterThanOrEqual(left.minX, 0); XCTAssertLessThanOrEqual(right.maxX, rect.maxX)
    }
    func testPixelFontWidth() {
        XCTAssertEqual(PixelFont.width(of: "21:47"), 5 * 4 + 1 + 4)
    }
    func testDrawingEveryStylePreservesGraphicsContext() throws {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 800, pixelsHigh: 450,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0))
        let context = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: bitmap))
        let old = NSGraphicsContext.current
        defer { NSGraphicsContext.current = old }
        NSGraphicsContext.current = context
        for style in ClockStyle.allCases {
            let config = InfoOverlayConfig(clockStyle: style, use24Hour: false, showSeconds: true, showMessage: true, message: "Hello")
            InfoOverlayRenderer.draw(config, in: NSRect(x: 0, y: 0, width: 800, height: 450), date: date(9, 30, 0))
            XCTAssertTrue(NSGraphicsContext.current === context)
        }
    }
}

final class PreviewDragTests: XCTestCase {
    @MainActor
    func testDraggingDownLowersTheClock() throws {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 360), styleMask: .borderless,
            backing: .buffered, defer: true)
        let view = LivePreviewView(theme: .moonPond, brightness: 0.6, layout: false)
        view.frame = NSRect(x: 0, y: 0, width: 640, height: 360)
        window.contentView = view
        var config = InfoOverlayConfig(); config.vertical = 0.5
        view.info = config
        var reported: [Double] = []
        view.onVerticalChange = { reported.append($0); view.info.vertical = $0 }
        let group = try XCTUnwrap(InfoOverlayRenderer.groupFrame(config, in: view.bounds))
        func event(_ type: NSEvent.EventType, _ y: CGFloat) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: NSPoint(x: group.midX, y: y), modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        view.mouseDown(with: event(.leftMouseDown, group.midY))
        XCTAssertEqual(try XCTUnwrap(reported.last), 0.5, accuracy: 0.001, "Grabbing must not jump")
        view.mouseDragged(with: event(.leftMouseDragged, group.midY - 60))
        view.mouseUp(with: event(.leftMouseUp, group.midY - 60))
        XCTAssertLessThan(try XCTUnwrap(reported.last), 0.5)
    }
}

final class PrimaryCoverTests: XCTestCase {
    func testOnlyPrimaryCoverTakesKeyboardFocus() {
        let primary = CoverWindow(contentRect: .init(x: 0, y: 0, width: 10, height: 10), styleMask: .borderless, backing: .buffered, defer: true)
        let other = CoverWindow(contentRect: .init(x: 0, y: 0, width: 10, height: 10), styleMask: .borderless, backing: .buffered, defer: true)
        primary.isPrimary = true
        XCTAssertTrue(primary.canBecomeKey)
        XCTAssertFalse(other.canBecomeKey)
    }
}
