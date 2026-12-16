import Foundation

/// Settings > Privacy > Show Link Previews.
///
/// Off by default. Turned on, Clipbara loads the page behind a link clip, the
/// way a browser would, to show its title and image on the card. Nothing goes
/// to a server of ours.
enum LinkPreviewPolicy {
    static let enabledDefaultsKey = "showsLinkPreviews"

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: enabledDefaultsKey)
    }

    /// Whether a link may be loaded for a preview.
    ///
    /// Opening a link is not always harmless. A sign-in link, a password reset
    /// or an unsubscribe link can be used up by a single visit, and a signed
    /// download link hands its credential to whoever loads it. Links that look
    /// like these, and links into the local network, keep the plain card.
    static func shouldFetch(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return false
        }
        guard let host = url.host?.lowercased(), !host.isEmpty else { return false }
        if isLocalOrAddress(host) { return false }
        if url.user != nil || url.password != nil { return false }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        for item in components?.queryItems ?? [] where isSensitiveQueryName(item.name) {
            return false
        }
        // Tokens sometimes ride in the fragment, as in OAuth implicit flows.
        if let fragment = components?.fragment?.lowercased(),
           fragment.contains("token=") || fragment.contains("code=") {
            return false
        }

        for segment in url.pathComponents where isSensitivePathSegment(segment) {
            return false
        }
        return true
    }

    // MARK: - Rules

    private static let sensitiveQueryNames: Set<String> = [
        "code", "key", "apikey", "api_key", "auth", "sig", "signature", "otp",
        "session", "sessionid", "sid", "ticket", "nonce", "state", "jwt",
        "expires", "policy", "hmac",
    ]

    private static let sensitiveQueryFragments = ["token", "secret", "password", "passwd", "credential"]

    static func isSensitiveQueryName(_ name: String) -> Bool {
        let name = name.lowercased()
        if sensitiveQueryNames.contains(name) { return true }
        if name.hasPrefix("x-amz-") || name.hasPrefix("x-goog-") { return true }
        return sensitiveQueryFragments.contains { name.contains($0) }
    }

    private static let sensitivePathSegments: Set<String> = [
        "login", "signin", "sign-in", "sign_in", "logout", "signout", "sign-out",
        "auth", "oauth", "oauth2", "sso", "callback", "invite", "invitation",
        "activate", "activation", "confirm", "confirmation", "approve",
    ]

    private static let sensitivePathFragments = ["reset", "verify", "verification", "magic", "unsubscribe", "password", "token"]

    static func isSensitivePathSegment(_ segment: String) -> Bool {
        let segment = segment.lowercased()
        if sensitivePathSegments.contains(segment) { return true }
        return sensitivePathFragments.contains { segment.contains($0) }
    }

    private static let localSuffixes = [".local", ".localhost", ".internal", ".lan", ".home", ".corp", ".intranet", ".home.arpa"]

    /// Single-label names, local suffixes and literal IP addresses. Literal
    /// addresses are almost always a router, a NAS or a dev server.
    static func isLocalOrAddress(_ host: String) -> Bool {
        if host == "localhost" { return true }
        if !host.contains(".") { return true }
        if host.contains(":") { return true } // IPv6
        if localSuffixes.contains(where: { host.hasSuffix($0) }) { return true }
        let isIPv4 = host.split(separator: ".").allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
        return isIPv4
    }
}
