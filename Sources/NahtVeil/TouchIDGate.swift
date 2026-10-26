import AppKit
import LocalAuthentication
import LocalAuthenticationEmbeddedUI

enum TouchIDOutcome {
    case authenticated
    case unavailable(String?)
    case interrupted
    case cancelled
}

/// Embeds the system Touch ID affordance in an already-visible cover view.
final class TouchIDGate {
    private(set) var active = false

    private var context: LAContext?
    private var authenticationView: LAAuthenticationView?
    private weak var host: NSView?
    private var generation: UInt64 = 0

    func start(in host: NSView, reason: String, completion: @escaping (TouchIDOutcome) -> Void) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self, weak host] in
                guard let self, let host else { return }
                self.start(in: host, reason: reason, completion: completion)
            }
            return
        }

        guard !active else { return }

        let context = LAContext()
        context.localizedFallbackTitle = ""
        var availabilityError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                        error: &availabilityError) else {
            completion(.unavailable(availabilityError?.localizedDescription))
            return
        }

        generation &+= 1
        let request = generation
        active = true
        self.context = context
        self.host = host

        // .large needs 128×128 and was clipped by the old 80×64 host.
        // Center the regular system control at its natural size without stretching.
        let view = LAAuthenticationView(context: context, controlSize: .regular)
        let size = view.fittingSize
        view.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(view)
        NSLayoutConstraint.activate([
            view.centerXAnchor.constraint(equalTo: host.centerXAnchor),
            view.centerYAnchor.constraint(equalTo: host.centerYAnchor),
            view.widthAnchor.constraint(equalToConstant: size.width > 0 ? size.width : 64),
            view.heightAnchor.constraint(equalToConstant: size.height > 0 ? size.height : 64)
        ])
        host.layoutSubtreeIfNeeded()
        authenticationView = view

        // Let the embedded view mount before beginning authentication.
        DispatchQueue.main.async { [weak self, weak context] in
            guard let self, let context,
                  self.active, self.generation == request else { return }
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                   localizedReason: reason) { [weak self] success, error in
                DispatchQueue.main.async { [weak self] in
                    guard let self,
                          self.active,
                          self.generation == request else { return }
                    let outcome: TouchIDOutcome
                    if success {
                        outcome = .authenticated
                    } else {
                        outcome = Self.classify(error)
                    }
                    self.finish(request: request)
                    completion(outcome)
                }
            }
        }
    }

    func cancel() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.cancel() }
            return
        }

        generation &+= 1
        active = false
        context?.invalidate()
        context = nil
        removeOwnedView()
    }

    private func finish(request: UInt64) {
        guard active, generation == request else { return }
        active = false
        context = nil
        removeOwnedView()
    }

    private func removeOwnedView() {
        authenticationView?.removeFromSuperview()
        authenticationView = nil
        host = nil
    }

    private static func classify(_ error: Error?) -> TouchIDOutcome {
        guard let error else { return .unavailable(nil) }
        switch (error as NSError).code {
        case LAError.userCancel.rawValue:
            return .cancelled
        case LAError.systemCancel.rawValue:
            return .interrupted
        default:
            return .unavailable(error.localizedDescription)
        }
    }
}
