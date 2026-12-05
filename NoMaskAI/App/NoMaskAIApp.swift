import SwiftUI
import UIKit
import WebKit

@main
struct NoMaskAIApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

enum Palette {
    static let background = Color(red: 13 / 255, green: 13 / 255, blue: 13 / 255)
    static let surface = Color(red: 20 / 255, green: 20 / 255, blue: 19 / 255)
    static let ink = Color(red: 242 / 255, green: 242 / 255, blue: 236 / 255)
    static let muted = Color(red: 242 / 255, green: 242 / 255, blue: 236 / 255).opacity(0.62)
    static let lime = Color(red: 216 / 255, green: 250 / 255, blue: 90 / 255)
    static let bar = Color(red: 16 / 255, green: 16 / 255, blue: 16 / 255)
}

enum WebKitStore {
    static let processPool = WKProcessPool()
    static var dataStore: WKWebsiteDataStore { .default() }
}

enum Site {
    static let origin = "https://nomask.ai"
    static let chat = URL(string: "https://nomask.ai/chat")!
    static let login = URL(string: "https://nomask.ai/login")!
    static let register = URL(string: "https://nomask.ai/register")!
    static let settings = URL(string: "https://nomask.ai/settings")!
    static let googleLogin = URL(string: "https://nomask.ai/auth/google/login")!

    /// NoMask's own login is a same-window link to /auth/google/login, which 302s to
    /// accounts.google.com and returns to /auth/google/callback. Email login is on /login.
    private static let authDomains: [String] = [
        "nomask.ai",
        "google.com", "googleapis.com", "gstatic.com", "googleusercontent.com",
        "ggpht.com", "google.com.ng", "youtube.com", "ytimg.com",
        "apple.com", "icloud.com", "identity.apple.com",
        "clerk.com", "clerk.dev", "accounts.dev",
        "auth0.com",
        "supabase.co", "supabase.in",
        "firebaseapp.com", "firebase.com", "firebaseio.com",
        "cloudflare.com", "cloudflareinsights.com", "challenges.cloudflare.com",
        "recaptcha.net", "hcaptcha.com",
        "microsoftonline.com", "microsoft.com", "live.com", "office.com",
        "github.com", "githubusercontent.com",
        "facebook.com", "fbcdn.net", "fb.com",
        "twitter.com", "x.com", "twimg.com",
        "okta.com"
    ]

    static var safariUserAgent: String {
        let version = UIDevice.current.systemVersion
        let osToken = version.replacingOccurrences(of: ".", with: "_")
        let parts = version.split(separator: ".")
        let safariVersion = parts.prefix(2).joined(separator: ".")
        if UIDevice.current.userInterfaceIdiom == .pad {
            return "Mozilla/5.0 (iPad; CPU OS \(osToken) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/\(safariVersion) Mobile/15E148 Safari/604.1"
        }
        return "Mozilla/5.0 (iPhone; CPU iPhone OS \(osToken) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/\(safariVersion) Mobile/15E148 Safari/604.1"
    }

    static func host(of url: URL) -> String? {
        url.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }

    static func host(_ host: String, matchesDomain domain: String) -> Bool {
        host == domain || host.hasSuffix("." + domain)
    }

    static func isOwned(_ url: URL) -> Bool {
        guard let host = host(of: url) else { return false }
        return self.host(host, matchesDomain: "nomask.ai")
    }

    static func isAuthHost(_ url: URL) -> Bool {
        guard let host = host(of: url) else { return false }
        return authDomains.contains { self.host(host, matchesDomain: $0) }
    }

    static func staysInPrimaryWebView(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "about" || scheme == "blob" || scheme == "data" { return true }
        if scheme != "http" && scheme != "https" { return false }
        return isOwned(url) || isAuthHost(url)
    }

    static func isGoogleHost(_ url: URL) -> Bool {
        guard let host = host(of: url) else { return false }
        return ["google.com", "googleapis.com", "gstatic.com", "googleusercontent.com", "ggpht.com"]
            .contains { self.host(host, matchesDomain: $0) }
    }

    static func isGoogleBlocked(url: URL, html: String? = nil) -> Bool {
        let hay = (url.absoluteString + "\n" + (html ?? "")).lowercased()
        let markers = [
            "disallowed_useragent",
            "403.error",
            "this browser or app may not be secure",
            "this browser may not be secure",
            "doesn't comply with our google oauth 2.0 policy",
            "does not comply with our google oauth",
            "secure-browsers",
            "webviewaccessdenied"
        ]
        return markers.contains { hay.contains($0) }
    }
}
