import XCTest
@testable import NahtVeil

final class SessionActivityMonitorTests: XCTestCase {
    private var available: SessionActivityMonitor.Snapshot {
        .init(onConsole: true, loginDone: true, screenLocked: nil, consoleLocked: false)
    }

    func testAbsentSessionLockKeyNeedsAnExplicitUnlockedConsole() {
        var snapshot = available
        let monitor = SessionActivityMonitor(readSnapshot: { snapshot })
        XCTAssertFalse(monitor.refresh())
        snapshot.consoleLocked = nil
        XCTAssertTrue(monitor.refresh())
        snapshot.screenLocked = false
        XCTAssertFalse(monitor.refresh())
    }

    func testLaunchingAlreadyLockedBlocksBeforeAnyNotifications() {
        var snapshot = available
        snapshot.consoleLocked = true
        let monitor = SessionActivityMonitor(readSnapshot: { snapshot })
        XCTAssertTrue(monitor.refresh())
        snapshot.consoleLocked = false
        snapshot.screenLocked = true
        XCTAssertTrue(monitor.refresh())
    }

    func testLockEventSurvivesMissingOrStaleSnapshotUntilUnlock() {
        let monitor = SessionActivityMonitor(readSnapshot: { self.available })
        XCTAssertFalse(monitor.refresh())
        monitor.receive(.screenLocked)
        XCTAssertTrue(monitor.refresh())
        monitor.receive(.sessionActive)
        XCTAssertTrue(monitor.refresh(), "Becoming active is not proof of unlocking")
        monitor.receive(.screenUnlocked)
        XCTAssertFalse(monitor.refresh())
    }

    func testUnlockDoesNotOverrideAStillLockedSnapshot() {
        var snapshot = available
        snapshot.screenLocked = true
        let monitor = SessionActivityMonitor(readSnapshot: { snapshot })
        monitor.receive(.screenLocked)
        monitor.receive(.screenUnlocked)
        XCTAssertTrue(monitor.refresh())
        snapshot.screenLocked = nil
        XCTAssertFalse(monitor.refresh())
    }

    func testInactiveAndIncompleteSessionsBlockActivation() {
        var snapshot = available
        let monitor = SessionActivityMonitor(readSnapshot: { snapshot })
        snapshot.onConsole = false
        XCTAssertTrue(monitor.refresh())
        snapshot.onConsole = nil
        XCTAssertTrue(monitor.refresh())
        snapshot = available
        snapshot.loginDone = false
        XCTAssertTrue(monitor.refresh())
        snapshot.loginDone = nil
        XCTAssertTrue(monitor.refresh())
    }

    func testUserSwitchAndSleepRemainBlockedUntilTheirOwnResumeEvents() {
        let monitor = SessionActivityMonitor(readSnapshot: { self.available })
        monitor.receive(.sessionInactive)
        monitor.receive(.screenUnlocked)
        XCTAssertTrue(monitor.refresh())
        monitor.receive(.willSleep)
        monitor.receive(.sessionActive)
        XCTAssertTrue(monitor.refresh())
        monitor.receive(.didWake)
        XCTAssertFalse(monitor.refresh())
    }
}
