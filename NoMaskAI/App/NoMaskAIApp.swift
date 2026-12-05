import SwiftUI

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

enum Site {
    static let origin = "https://nomask.ai"
    static let chat = URL(string: "https://nomask.ai/chat")!
    static let login = URL(string: "https://nomask.ai/login")!
    static let register = URL(string: "https://nomask.ai/register")!
    static let settings = URL(string: "https://nomask.ai/settings")!
    static let allowedHosts: Set<String> = [
        "nomask.ai", "www.nomask.ai", "api.nomask.ai", "docs.nomask.ai"
    ]

    static func isOwned(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return allowedHosts.contains(host)
    }
}
