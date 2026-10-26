import AppKit
import LocalAuthentication
import LocalAuthenticationEmbeddedUI

/// System-owned Touch ID/password UI anchored to an existing app window.
final class AuthenticationGate {
    private(set) var pending = false
    private var right: LARight?
    private var generation: UInt64 = 0

    func authenticate(in window: NSWindow, reason: String, completion: @escaping (Bool, String?) -> Void) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self, weak window] in
                guard let window else { completion(false, nil); return }
                self?.authenticate(in: window, reason: reason, completion: completion)
            }
            return
        }
        guard !pending else { completion(false, nil); return }
        generation &+= 1
        let request = generation
        let authorization = LARight()
        right = authorization; pending = true
        authorization.checkCanAuthorize { [weak self, weak window] error in
            DispatchQueue.main.async { [weak self, weak window] in
                guard let self, self.pending, self.generation == request else { return }
                if let error {
                    self.finish(request: request, success: false, message: error.localizedDescription, completion: completion)
                    return
                }
                guard let window else {
                    self.finish(request: request, success: false, message: nil, completion: completion)
                    return
                }
                authorization.authorize(localizedReason: reason, in: window) { [weak self] error in
                    DispatchQueue.main.async { [weak self] in
                        self?.finish(request: request, success: error == nil,
                            message: error?.localizedDescription, completion: completion)
                    }
                }
            }
        }
    }

    /// Invalidate the request before revoking the right so stale completions cannot dismiss the veil.
    func cancel() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.cancel() }; return
        }
        generation &+= 1; pending = false
        right?.deauthorize(completion: {})
        right = nil
    }

    private func finish(request: UInt64, success: Bool, message: String?, completion: @escaping (Bool, String?) -> Void) {
        guard pending, generation == request else { return }
        pending = false
        right?.deauthorize(completion: {})
        right = nil
        completion(success, message)
    }
}
