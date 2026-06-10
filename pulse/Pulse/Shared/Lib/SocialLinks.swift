import UIKit

/// Social integration helpers (PRD §5.5). Strategy: try the installed app's
/// URL scheme first, fall back to the web profile. We use `open`'s completion
/// instead of `canOpenURL` so we don't need LSApplicationQueriesSchemes.
enum SocialPlatform: String, CaseIterable, Identifiable, Codable {
    case instagram, x, linkedin, tiktok

    var id: String { rawValue }

    var label: String {
        switch self {
        case .instagram: return "Instagram"
        case .x: return "X"
        case .linkedin: return "LinkedIn"
        case .tiktok: return "TikTok"
        }
    }

    var symbol: String {
        switch self {
        case .instagram: return "camera.circle.fill"
        case .x: return "number.circle.fill"
        case .linkedin: return "briefcase.circle.fill"
        case .tiktok: return "music.note.tv.fill"
        }
    }

    func appURL(handle: String) -> URL? {
        switch self {
        case .instagram: return URL(string: "instagram://user?username=\(handle)")
        case .x: return URL(string: "twitter://user?screen_name=\(handle)")
        case .linkedin: return URL(string: "linkedin://company/\(handle)")
        case .tiktok: return URL(string: "snssdk1233://user/profile/\(handle)")
        }
    }

    func webURL(handle: String) -> URL {
        switch self {
        case .instagram: return URL(string: "https://instagram.com/\(handle)")!
        case .x: return URL(string: "https://x.com/\(handle)")!
        case .linkedin: return URL(string: "https://www.linkedin.com/company/\(handle)")!
        case .tiktok: return URL(string: "https://www.tiktok.com/@\(handle)")!
        }
    }
}

@MainActor
enum SocialLinker {
    /// Deep-link into the native app when installed, else open the web profile.
    static func open(_ platform: SocialPlatform, handle: String) {
        let web = platform.webURL(handle: handle)
        guard let app = platform.appURL(handle: handle) else {
            UIApplication.shared.open(web)
            return
        }
        UIApplication.shared.open(app, options: [:]) { success in
            if !success {
                UIApplication.shared.open(web)
            }
        }
    }

    /// Pre-composed share copy for achievements ("Share Achievement" flow).
    static func achievementShareText(title: String, memberName: String) -> String {
        "\(memberName) just earned \"\(title)\" in Pulse, the FBLA member app! #FBLA #FutureBusinessLeaders"
    }
}
