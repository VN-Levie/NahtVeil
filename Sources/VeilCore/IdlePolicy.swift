import Foundation

/// Determines whether the idle veil may activate at the current moment.
public struct IdlePolicy {
    public static func shouldActivate(
        idleSeconds: Double,
        now: TimeInterval,
        delayMinutes: Int,
        visible: Bool,
        sessionLocked: Bool,
        lastDismissal: TimeInterval
    ) -> Bool {
        guard delayMinutes > 0,
              !visible,
              !sessionLocked,
              idleSeconds.isFinite,
              idleSeconds >= 0,
              now.isFinite,
              now >= 0,
              lastDismissal.isFinite,
              lastDismissal >= 0 else {
            return false
        }

        let delaySeconds = Double(delayMinutes) * 60
        guard delaySeconds.isFinite else {
            return false
        }

        guard idleSeconds >= delaySeconds else {
            return false
        }

        let sinceDismissal = now - lastDismissal
        return sinceDismissal.isFinite && sinceDismissal >= delaySeconds
    }
}
