import Foundation
import IOKit.pwr_mgt

/// Poll only while the veil is hidden, when its own AwakeLease has been released.
final class DisplayActivityMonitor {
    private(set) var displayInUse: Bool?
    private(set) var lastActivity: TimeInterval = 0
    private let readDisplayInUse: () -> Bool?

    init(readDisplayInUse: @escaping () -> Bool? = DisplayActivityMonitor.readSystemDisplayActivity) {
        self.readDisplayInUse = readDisplayInUse
    }

    func poll(now: TimeInterval) {
        let current = readDisplayInUse()
        // A failed read postpones auto-start. Start a full cooldown when playback
        // ends (or reads recover), even if there has been no physical input.
        if current != false || displayInUse != false { lastActivity = now }
        displayInUse = current
    }

    static func readSystemDisplayActivity() -> Bool? {
        var status: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess,
              let values = status?.takeRetainedValue() as? [String: Any] else { return nil }
        return displayActivity(in: values)
    }

    static func displayActivity(in status: [String: Any]) -> Bool? {
        guard let level = status[kIOPMAssertionTypePreventUserIdleDisplaySleep] as? NSNumber else { return nil }
        // The aggregate status is zero/nonzero, unlike an individual assertion's 0/255 level.
        return level.intValue != 0
    }
}
