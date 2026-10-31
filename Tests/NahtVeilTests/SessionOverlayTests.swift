import AppKit
import XCTest
@testable import NahtVeil

@MainActor
final class SessionOverlayTests: XCTestCase {
    private func makeController(_ monitor: SessionActivityMonitor) -> (AppController, URL) {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("NahtVeil-session-test-\(UUID())")
        let controller = AppController(sessionActivity: monitor,
            diagnosticURL: directory.appendingPathComponent("state.json"))
        controller.requireAuthentication = false
        return (controller, directory)
    }

    func testNewCoverIsRefusedWhileAlreadyLocked() {
        let monitor = SessionActivityMonitor(readSnapshot: {
            .init(onConsole: true, loginDone: true, screenLocked: nil, consoleLocked: true)
        })
        let (controller, directory) = makeController(monitor)
        defer { try? FileManager.default.removeItem(at: directory) }
        controller.showOverlay(reason: "idle")
        XCTAssertFalse(controller.overlayVisible)
        controller.showOverlay(reason: "hotkey-or-menu")
        XCTAssertFalse(controller.overlayVisible)
    }

    func testLockAndWakeKeepAnExistingCoverUntilNormalDismissal() throws {
        guard SessionActivityMonitor.readSystemSnapshot().permitsActivation, !NSScreen.screens.isEmpty else {
            throw XCTSkip("The native cover test needs an available desktop")
        }
        let monitor = SessionActivityMonitor(readSnapshot: {
            .init(onConsole: true, loginDone: true, screenLocked: nil, consoleLocked: false)
        })
        let (controller, directory) = makeController(monitor)
        defer {
            controller.hideOverlay(reason: "test-cleanup")
            try? FileManager.default.removeItem(at: directory)
        }
        controller.showOverlay(reason: "test")
        XCTAssertTrue(controller.overlayVisible)
        let originalCovers = NSApp.windows.filter { $0 is CoverWindow }
        for event: SessionActivityMonitor.Event in [.screenLocked, .sessionInactive, .willSleep, .didWake, .sessionActive] {
            controller.receiveSessionEvent(event)
            XCTAssertTrue(controller.overlayVisible, "An existing cover must survive \(event)")
            let state = try diagnostics(directory)
            XCTAssertEqual(state["powerAssertions"] as? Int, 0)
            XCTAssertEqual(state["sessionBlocksActivation"] as? Bool, true)
        }
        controller.screensChanged()
        XCTAssertEqual(Set(NSApp.windows.filter { $0 is CoverWindow }.map(ObjectIdentifier.init)),
            Set(originalCovers.map(ObjectIdentifier.init)), "Display changes must not rebuild covers while locked")
        controller.receiveSessionEvent(.screenUnlocked)
        XCTAssertTrue(controller.overlayVisible, "Unlocking macOS must not dismiss NahtVeil")
        let state = try diagnostics(directory)
        XCTAssertEqual(state["sessionBlocksActivation"] as? Bool, false)
        XCTAssertEqual(state["powerAssertions"] as? Int, 2)
        XCTAssertTrue(originalCovers.allSatisfy { !$0.isVisible }, "Deferred layout should replace old covers after unlocking")
        controller.hideOverlay(reason: "test-dismissal")
        XCTAssertFalse(controller.overlayVisible)
    }

    private func diagnostics(_ directory: URL) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("state.json"))) as? [String: Any])
    }
}
