import Foundation

/// Determines whether the idle veil may activate at the current moment.
public struct IdlePolicy {
    public static func shouldActivate(
        idleSeconds: Double,
        now: TimeInterval,
        delayMinutes: Int,
        visible: Bool,
        sessionLocked: Bool,
        lastDismissal: TimeInterval,
        displayInUse: Bool = false,
        lastDisplayActivity: TimeInterval = 0
    ) -> Bool {
        guard delayMinutes > 0,
              !visible,
              !sessionLocked,
              !displayInUse,
              idleSeconds.isFinite,
              idleSeconds >= 0,
              now.isFinite,
              now >= 0,
              lastDismissal.isFinite,
              lastDismissal >= 0,
              lastDisplayActivity.isFinite,
              lastDisplayActivity >= 0 else {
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
        let sinceDisplayActivity = now - lastDisplayActivity
        return sinceDismissal.isFinite && sinceDismissal >= delaySeconds
            && sinceDisplayActivity.isFinite && sinceDisplayActivity >= delaySeconds
    }
}
