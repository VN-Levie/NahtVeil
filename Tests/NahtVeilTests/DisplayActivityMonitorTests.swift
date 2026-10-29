import XCTest
import IOKit.pwr_mgt
import VeilCore
@testable import NahtVeil

final class DisplayActivityMonitorTests: XCTestCase {
    func testOnlyDisplaySleepPreventionCountsAsDisplayActivity() {
        let display = kIOPMAssertionTypePreventUserIdleDisplaySleep
        let system = kIOPMAssertionTypePreventUserIdleSystemSleep
        XCTAssertEqual(DisplayActivityMonitor.displayActivity(in: [display: 0, system: 1]), false)
        XCTAssertEqual(DisplayActivityMonitor.displayActivity(in: [display: 1, system: 0]), true)
        XCTAssertEqual(DisplayActivityMonitor.displayActivity(in: [display: 255]), true)
        XCTAssertNil(DisplayActivityMonitor.displayActivity(in: [:]))
        XCTAssertNil(DisplayActivityMonitor.displayActivity(in: [display: "invalid"]))
    }

    func testVideoPreventsActivationThenStartsFullFifteenMinuteCooldown() {
        var playing: Bool? = false
        let monitor = DisplayActivityMonitor(readDisplayInUse: { playing })
        monitor.poll(now: 0)
        XCTAssertTrue(shouldActivate(monitor, now: 900))

        playing = true
        monitor.poll(now: 901)
        monitor.poll(now: 3_600)
        XCTAssertFalse(shouldActivate(monitor, now: 3_600))

        playing = false
        monitor.poll(now: 3_601)
        XCTAssertFalse(shouldActivate(monitor, now: 3_601))
        monitor.poll(now: 4_500)
        XCTAssertFalse(shouldActivate(monitor, now: 4_500))
        monitor.poll(now: 4_501)
        XCTAssertTrue(shouldActivate(monitor, now: 4_501))
    }

    func testQueryFailurePostponesAutoStartAndRecoveryRestartsCooldown() {
        var reading: Bool? = false
        let monitor = DisplayActivityMonitor(readDisplayInUse: { reading })
        monitor.poll(now: 0)
        reading = nil
        monitor.poll(now: 1_000)
        XCTAssertFalse(shouldActivate(monitor, now: 2_000))
        reading = false
        monitor.poll(now: 2_001)
        XCTAssertFalse(shouldActivate(monitor, now: 2_900))
        monitor.poll(now: 2_901)
        XCTAssertTrue(shouldActivate(monitor, now: 2_901))
    }

    func testPlaybackResumingRestartsCooldownAgain() {
        var playing: Bool? = true
        let monitor = DisplayActivityMonitor(readDisplayInUse: { playing })
        monitor.poll(now: 1_000)
        playing = false
        monitor.poll(now: 1_001)
        playing = true
        monitor.poll(now: 1_800)
        playing = false
        monitor.poll(now: 1_801)
        XCTAssertFalse(shouldActivate(monitor, now: 2_700))
        XCTAssertTrue(shouldActivate(monitor, now: 2_701))
    }

    func testNativeIOKitDisplayAssertionIsDetected() throws {
        _ = try XCTUnwrap(DisplayActivityMonitor.readSystemDisplayActivity(), "IOKit status must be readable")
        var assertion = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn), "NahtVeil display activity test" as CFString, &assertion)
        XCTAssertEqual(result, kIOReturnSuccess)
        guard result == kIOReturnSuccess else { return }
        defer { IOPMAssertionRelease(assertion) }
        XCTAssertEqual(DisplayActivityMonitor.readSystemDisplayActivity(), true)
    }

    private func shouldActivate(_ monitor: DisplayActivityMonitor, now: TimeInterval) -> Bool {
        IdlePolicy.shouldActivate(idleSeconds: now, now: now, delayMinutes: 15,
            visible: false, sessionLocked: false, lastDismissal: 0,
            displayInUse: monitor.displayInUse != false, lastDisplayActivity: monitor.lastActivity)
    }
}
