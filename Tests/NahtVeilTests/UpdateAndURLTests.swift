import AppKit
import XCTest
@testable import NahtVeil

final class UpdateAndURLTests: XCTestCase {
    func testSeparateURLPermissionsDefaultToDeny() throws {
        for action in ["show", "toggle", "hide", "settings", "show-remote"] {
            let url = try XCTUnwrap(URL(string: "nahtveil://" + action))
            XCTAssertNil(URLCommand.allowed(url, general: false, remote: false))
            let remote = URLCommand.allowed(url, general: false, remote: true)
            let local = URLCommand.allowed(url, general: true, remote: false)
            if action == "show-remote" {
                XCTAssertEqual(remote, .remoteShow)
                XCTAssertNil(local)
            } else {
                XCTAssertNil(remote)
                XCTAssertEqual(local?.rawValue, action)
            }
        }
    }

    func testRejectAmbiguousOrUnsupportedCommands() throws {
        for input in ["nahtveil://hide/other", "nahtveil://show-remote?hide", "nahtveil://hide#show",
                      "nahtveil://show@hide", "nahtveil://show:80", "nahtveil://install", "https://show"] {
            XCTAssertNil(URLCommand.allowed(try XCTUnwrap(URL(string: input)), general: true, remote: true))
        }
    }

    @MainActor
    func testUpdateGateRechecksSessionAndDisplayState() {
        _ = NSApplication.shared
        var locked = false
        let monitor = SessionActivityMonitor(readSnapshot: {
            .init(onConsole: true, loginDone: true, screenLocked: nil, consoleLocked: locked)
        })
        let controller = AppController(sessionActivity: monitor)
        XCTAssertTrue(controller.canBeginUpdate())
        controller.setDisplaysSleeping(true)
        XCTAssertFalse(controller.canBeginUpdate())
        controller.setDisplaysSleeping(false)
        XCTAssertTrue(controller.canBeginUpdate())
        locked = true
        XCTAssertFalse(controller.canBeginUpdate())
        controller.updateRelaunching = true
        XCTAssertEqual(controller.applicationShouldTerminate(NSApp), .terminateCancel)
        XCTAssertFalse(controller.updateRelaunching)
        locked = false
        XCTAssertTrue(controller.canBeginUpdate())
    }
}
