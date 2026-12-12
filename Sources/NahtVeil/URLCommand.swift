import Foundation

/// Custom URL schemes do not identify the caller. The remote route can only
/// show the veil and does not enable general commands or authorize dismissal.
enum URLCommand: String {
    case toggle, show, hide, settings
    case remoteShow = "show-remote"

    static func allowed(_ url: URL, general: Bool, remote: Bool) -> Self? {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme?.lowercased() == "nahtveil",
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.query == nil, parts.fragment == nil, parts.path.isEmpty || parts.path == "/",
              let host = parts.host, let action = Self(rawValue: host) else { return nil }
        return (action == .remoteShow ? remote : general) ? action : nil
    }
}
