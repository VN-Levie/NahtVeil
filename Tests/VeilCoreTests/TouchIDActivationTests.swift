import XCTest
@testable import VeilCore

final class TouchIDActivationTests: XCTestCase {
    func testInteractionModeDoesNotStartAuthenticationJustForShowingTheVeil() {
        XCTAssertFalse(TouchIDActivation.interaction.armsOnShow)
        XCTAssertTrue(TouchIDActivation.interaction.armsOnCoverInteraction)
    }
    func testContinuousAndShortcutModesHaveDistinctTriggers() {
        XCTAssertTrue(TouchIDActivation.continuous.armsOnShow)
        XCTAssertFalse(TouchIDActivation.continuous.armsOnCoverInteraction)
        XCTAssertFalse(TouchIDActivation.shortcutOnly.armsOnShow)
        XCTAssertFalse(TouchIDActivation.shortcutOnly.armsOnCoverInteraction)
    }
}
