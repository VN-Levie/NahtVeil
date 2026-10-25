import LocalAuthentication

/// Coordinates one user-authenticated dismissal at a time.
final class AuthenticationGate {
    private(set) var pending = false

    private var context: LAContext?
    private var generation: UInt64 = 0

    func authenticate(
        reason: String,
        cancelTitle: String,
        completion: @escaping (Bool, String?) -> Void
    ) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.authenticate(reason: reason, cancelTitle: cancelTitle, completion: completion)
            }
            return
        }

        guard !pending else {
            completion(false, nil)
            return
        }

        generation &+= 1
        let requestGeneration = generation
        let authenticationContext = LAContext()
        authenticationContext.localizedCancelTitle = cancelTitle
        context = authenticationContext
        pending = true

        var evaluationError: NSError?
        if !authenticationContext.canEvaluatePolicy(.deviceOwnerAuthentication, error: &evaluationError) {
            finish(
                generation: requestGeneration,
                success: false,
                message: evaluationError?.localizedDescription ?? "Device authentication is unavailable.",
                completion: completion
            )
            return
        }

        authenticationContext.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: reason
        ) { [weak self] success, error in
            let message = error?.localizedDescription
            DispatchQueue.main.async { [weak self] in
                self?.finish(
                    generation: requestGeneration,
                    success: success,
                    message: message,
                    completion: completion
                )
            }
        }
    }

    func cancel() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.cancel() }
            return
        }

        generation &+= 1
        pending = false
        context?.invalidate()
        context = nil
    }

    private func finish(
        generation requestGeneration: UInt64,
        success: Bool,
        message: String?,
        completion: @escaping (Bool, String?) -> Void
    ) {
        guard pending, generation == requestGeneration else { return }
        pending = false
        context = nil
        completion(success, message)
    }
}
