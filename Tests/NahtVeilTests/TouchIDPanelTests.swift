import XCTest
import AppKit
import LocalAuthentication
import LocalAuthenticationEmbeddedUI
@testable import NahtVeil

final class TouchIDPanelTests: XCTestCase {
    @MainActor
    func testPixelGateKeepsContentAndNativeControlInsideTheCard() {
        _ = NSApplication.shared
        let controller = AppController()
        for language in AppLanguage.allCases {
            controller.language = language
            let panel = TouchIDPanel(controller: controller)
            let window = NSWindow(contentRect: panel.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = panel
            for (state, text) in [
                (TouchIDPresentation.standby, controller.t("Click or press a key, then touch the sensor", "Click hoặc gõ phím, rồi chạm cảm biến")),
                (.waiting, controller.t("Touch the Touch ID sensor", "Chạm cảm biến Touch ID")),
                (.paused, controller.t("Touch ID paused · use ⌃⌘C", "Touch ID tạm dừng · dùng ⌃⌘C"))
            ] {
                panel.setPresentation(state, text: text)
                panel.layoutSubtreeIfNeeded()
                XCTAssertFalse(panel.hasAmbiguousLayout)
                for child in panel.subviews {
                    XCTAssertTrue(panel.bounds.contains(child.frame), "Clipped \(type(of: child)) in \(language): \(child.frame)")
                }
            }
            // Query the public native size without starting a biometric session.
            let native = LAAuthenticationView(context: LAContext(), controlSize: .regular)
            XCTAssertLessThanOrEqual(native.fittingSize.width, panel.host.bounds.width)
            XCTAssertLessThanOrEqual(native.fittingSize.height, panel.host.bounds.height)
        }
    }
}
