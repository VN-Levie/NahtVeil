import XCTest
import AppKit
import Carbon
@testable import NahtVeil

final class LaunchContextTests: XCTestCase {
    private func event(_ id: AEEventID) -> NSAppleEventDescriptor {
        NSAppleEventDescriptor(eventClass: kCoreEventClass, eventID: id,
            targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
    }
    func testLoginItemLaunchIsDifferentFromOrdinaryLaunch() {
        let launch = event(kAEOpenApplication)
        XCTAssertFalse(LaunchContext.isLoginLaunch(launch))
        launch.setParam(NSAppleEventDescriptor(enumCode: keyAELaunchedAsLogInItem), forKeyword: keyAEPropData)
        XCTAssertTrue(LaunchContext.isLoginLaunch(launch))
        XCTAssertFalse(LaunchContext.isLoginLaunch(nil))
    }
    func testSystemTerminationReasonsBypassTheAppDismissalGate() {
        for reason in [kAEShutDown, kAERestart, kAEReallyLogOut, kAELogOut, kAEQuitAll] {
            let quit = event(kAEQuitApplication)
            quit.setParam(NSAppleEventDescriptor(enumCode: reason), forKeyword: kAEQuitReason)
            XCTAssertTrue(LaunchContext.isSystemTermination(quit))
        }
        XCTAssertFalse(LaunchContext.isSystemTermination(event(kAEQuitApplication)))
        XCTAssertFalse(LaunchContext.isSystemTermination(nil))
    }
}
