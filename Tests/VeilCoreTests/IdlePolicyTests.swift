import XCTest
@testable import VeilCore

final class IdlePolicyTests: XCTestCase {
    func testZeroDelayDisablesActivation() {
        XCTAssertFalse(
            IdlePolicy.shouldActivate(
                idleSeconds: 3_600,
                now: 3_600,
                delayMinutes: 0,
                visible: false,
                sessionLocked: false,
                lastDismissal: 0
            )
        )
    }

    func testIdleIntervalMustReachThreshold() {
        XCTAssertFalse(makePolicy(idleSeconds: 599.99, now: 1_000))
        XCTAssertTrue(makePolicy(idleSeconds: 600, now: 1_000))
    }

    func testDismissalCooldownMustAlsoReachThreshold() {
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_599, lastDismissal: 1_000))
        XCTAssertTrue(makePolicy(idleSeconds: 600, now: 1_600, lastDismissal: 1_000))
    }

    func testVisibleOrLockedSessionRefusesActivation() {
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, visible: true))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, sessionLocked: true))
    }

    func testDisplayActivityBlocksEvenAfterInputIdleThreshold() {
        XCTAssertFalse(makePolicy(idleSeconds: 3_600, now: 3_600, displayInUse: true))
        XCTAssertFalse(makePolicy(idleSeconds: 3_600, now: 3_600, lastDisplayActivity: 3_001))
        XCTAssertTrue(makePolicy(idleSeconds: 3_600, now: 3_600, lastDisplayActivity: 3_000))
    }

    func testInvalidIntervalsRefuseActivation() {
        XCTAssertFalse(makePolicy(idleSeconds: -1, now: 1_000))
        XCTAssertFalse(makePolicy(idleSeconds: .nan, now: 1_000))
        XCTAssertFalse(makePolicy(idleSeconds: .infinity, now: 1_000))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: -1))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: .nan))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: .infinity))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDismissal: -1))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDismissal: .nan))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDismissal: .infinity))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, delayMinutes: -1))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDisplayActivity: -1))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDisplayActivity: .nan))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDisplayActivity: .infinity))
        XCTAssertFalse(makePolicy(idleSeconds: 600, now: 1_000, lastDisplayActivity: 1_001))
    }

    private func makePolicy(
        idleSeconds: Double,
        now: TimeInterval,
        delayMinutes: Int = 10,
        visible: Bool = false,
        sessionLocked: Bool = false,
        lastDismissal: TimeInterval = 0,
        displayInUse: Bool = false,
        lastDisplayActivity: TimeInterval = 0
    ) -> Bool {
        IdlePolicy.shouldActivate(
            idleSeconds: idleSeconds,
            now: now,
            delayMinutes: delayMinutes,
            visible: visible,
            sessionLocked: sessionLocked,
            lastDismissal: lastDismissal,
            displayInUse: displayInUse,
            lastDisplayActivity: lastDisplayActivity
        )
    }
}
