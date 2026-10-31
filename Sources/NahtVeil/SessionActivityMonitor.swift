import CoreGraphics
import Foundation
import IOKit

/// Combines current console state with events that must survive incomplete snapshots.
final class SessionActivityMonitor {
    struct Snapshot {
        var onConsole: Bool?
        var loginDone: Bool?
        var screenLocked: Bool?
        var consoleLocked: Bool?

        var permitsActivation: Bool {
            onConsole == true && loginDone == true
                && screenLocked != true && consoleLocked != true
                && (screenLocked == false || consoleLocked == false)
        }
    }

    enum Event {
        case screenLocked, screenUnlocked, sessionInactive, sessionActive, willSleep, didWake
    }

    private let readSnapshot: () -> Snapshot
    private var lockNotified = false
    private var inactiveNotified = false
    private var sleeping = false
    private(set) var blocksActivation = true

    init(readSnapshot: @escaping () -> Snapshot = SessionActivityMonitor.readSystemSnapshot) {
        self.readSnapshot = readSnapshot
    }

    func receive(_ event: Event) {
        switch event {
        case .screenLocked: lockNotified = true
        case .screenUnlocked: lockNotified = false
        case .sessionInactive: inactiveNotified = true
        case .sessionActive: inactiveNotified = false
        case .willSleep: sleeping = true
        case .didWake: sleeping = false
        }
    }

    @discardableResult func refresh() -> Bool {
        blocksActivation = lockNotified || inactiveNotified || sleeping || !readSnapshot().permitsActivation
        return blocksActivation
    }

    static func readSystemSnapshot() -> Snapshot {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        var consoleLocked: Bool?
        let root = IORegistryGetRootEntry(kIOMainPortDefault)
        if root != IO_OBJECT_NULL {
            defer { IOObjectRelease(root) }
            // These lock-property names are undocumented. Treat unavailable values
            // as unknown, and never use a false snapshot to clear a lock event.
            if let value = IORegistryEntryCreateCFProperty(root, "IOConsoleLocked" as CFString,
                kCFAllocatorDefault, 0)?.takeRetainedValue(), CFGetTypeID(value) == CFBooleanGetTypeID() {
                consoleLocked = value as? Bool
            }
        }
        return Snapshot(onConsole: session?[kCGSessionOnConsoleKey as String] as? Bool,
            loginDone: session?[kCGSessionLoginDoneKey as String] as? Bool,
            screenLocked: session?["CGSSessionScreenIsLocked"] as? Bool,
            consoleLocked: consoleLocked)
    }
}
