import AppKit
import XCTest
@testable import NahtVeil

@MainActor
final class PreviewPlaybackTests: XCTestCase {
    /// Exercise AppKit visibility notifications without ordering a window onto the desktop.
    private final class Window: NSWindow {
        var shown = false
        var covered = false
        var mini = false
        override var isVisible: Bool { shown }
        override var isMiniaturized: Bool { mini }
        override var occlusionState: NSWindow.OcclusionState { covered ? [] : [.visible] }
    }

    func testPreviewStopsWhenHiddenCoveredRemovedOrSuspended() {
        _ = NSApplication.shared
        let window = Window(contentRect: NSRect(x: 0, y: 0, width: 320, height: 180),
                            styleMask: .borderless, backing: .buffered, defer: true)
        let view = LivePreviewView(theme: .starVoyage, brightness: 0.65, layout: false)
        window.contentView = view
        func changed() {
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        XCTAssertFalse(view.isAnimating)
        window.shown = true
        changed()
        XCTAssertTrue(view.isAnimating)
        window.covered = true
        changed()
        XCTAssertFalse(view.isAnimating)
        window.covered = false
        window.mini = true
        changed()
        XCTAssertFalse(view.isAnimating)
        window.mini = false
        changed()
        XCTAssertTrue(view.isAnimating)
        view.framesPerSecond = 0
        XCTAssertFalse(view.isAnimating)
        view.framesPerSecond = 6
        XCTAssertTrue(view.isAnimating)
        window.contentView = nil
        changed()
        XCTAssertFalse(view.isAnimating)
    }
}
