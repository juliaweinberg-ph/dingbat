import Foundation

/// Webmail whose notifications are treated as email rather than as a website.
enum MailSite: String {
    case superhuman = "mail.superhuman.com"
    case gmail = "mail.google.com"

    var name: String {
        switch self {
        case .superhuman: return "Superhuman"
        case .gmail: return "Gmail"
        }
    }

    /// Gmail puts the subject on the first line of the body and a preview below it.
    /// nil when there's no clear line break, since a wrong guess would search for nothing useful.
    static func gmailParts(_ body: String?) -> (subject: String, preview: String)? {
        let lines = (body ?? "").components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.count > 1 else { return nil }
        return (lines[0], lines.dropFirst().joined(separator: " "))
    }
}

/// Where a notification came from, as precisely as its database record allows.
struct NotificationOrigin {
    /// Opens the exact conversation / message / email search. nil = just open the app or site.
    var link: URL?
    /// Website that sent it, for browser notifications.
    var site: String?
    /// Groups notifications from the same conversation.
    var thread: String?
    var isDirectMessage = false

    private static let superhumanExtension = "dcgcnpooblobhncpnddnhoendgbnglpn"

    init(bundleID: String, request: [String: Any]) {
        thread = request["thre"] as? String
        let identifier = request["iden"] as? String ?? ""
        let subtitle = (request["subt"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        switch bundleID.lowercased() {
        case "com.tinyspeck.slackmacgap":
            let slack = Self.slack(identifier)
            link = slack?.url
            isDirectMessage = slack?.isDM ?? false
        case "com.apple.mobilesms":
            // Only Messages' own scheme: other apps' default links can do things like place a call.
            if let text = request["durl"] as? String, let url = URL(string: text), url.scheme == "messages" { link = url }
            isDirectMessage = true
        default:
            let origin = Self.browserOrigin(request["usda"] as? Data)
            if origin?.host == Self.superhumanExtension {
                site = MailSite.superhuman.rawValue
                link = identifier.contains("-EMAIL-") ? Self.superhumanSearch(subject: subtitle) : nil
                if identifier.contains("-EMAIL-") { thread = subtitle.map { "email:" + Self.baseSubject($0) } }
            } else if let origin, origin.scheme == "https" {
                site = origin.host
                if origin.host == MailSite.gmail.rawValue { attachGmail(request["body"] as? String) }
            } else if let subtitle, Self.isDomain(subtitle) {
                // Whole subtitle only: a domain mentioned inside someone's text isn't the sender.
                site = subtitle.lowercased()
                if site == MailSite.gmail.rawValue { attachGmail(request["body"] as? String) }
            }
        }
    }

    private mutating func attachGmail(_ body: String?) {
        guard let subject = MailSite.gmailParts(body)?.subject else { return }
        link = Self.gmailSearch(subject: subject)
        thread = "email:" + Self.baseSubject(subject)
    }

    /// Slack IDs look like team|app|channel|timestamp, plus a second timestamp for thread replies.
    static func slack(_ identifier: String) -> (url: URL, isDM: Bool)? {
        let parts = identifier.split(separator: "|").map(String.init)
        guard parts.count >= 4,
              parts[0].range(of: "^[TE][A-Z0-9]+$", options: .regularExpression) != nil,
              parts[2].range(of: "^[CDG][A-Z0-9]+$", options: .regularExpression) != nil else { return nil }
        let stamps = parts[3...].filter { $0.range(of: #"^\d{10}\.\d{6}$"#, options: .regularExpression) != nil }.sorted()
        var components = URLComponents()
        components.scheme = "slack"
        components.host = "channel"
        components.queryItems = [URLQueryItem(name: "team", value: parts[0]), URLQueryItem(name: "id", value: parts[2])]
        // A reply is always newer than the message that started its thread.
        if let message = stamps.last { components.queryItems?.append(URLQueryItem(name: "message", value: message)) }
        if let parent = stamps.first, stamps.count > 1, parent != stamps.last {
            components.queryItems?.append(URLQueryItem(name: "thread_ts", value: parent))
        }
        return components.url.map { ($0, parts[2].hasPrefix("D")) }
    }

    /// Superhuman notifications carry a message ID but neither the conversation ID nor the account,
    /// so search for the subject instead.
    static func superhumanSearch(subject: String?) -> URL? {
        subjectQuery(subject).flatMap { URL(string: "https://mail.superhuman.com/search/" + $0) }
    }

    /// Opens in whichever Gmail account is first in the browser.
    static func gmailSearch(subject: String?) -> URL? {
        subjectQuery(subject).flatMap { URL(string: "https://mail.google.com/mail/#search/" + $0) }
    }

    private static func subjectQuery(_ subject: String?) -> String? {
        guard let subject else { return nil }
        var clean = baseSubject(subject).replacingOccurrences(of: "\"", with: " ")
        // A shortened subject ends mid-word, which an exact search would never match.
        if clean.hasSuffix("…") || clean.hasSuffix("...") {
            clean = clean.split(separator: " ").dropLast().joined(separator: " ")
        }
        guard !clean.isEmpty else { return nil }
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-_.~")
        return "subject:\"\(clean)\"".addingPercentEncoding(withAllowedCharacters: allowed)
    }

    static func baseSubject(_ subject: String) -> String {
        subject.replacingOccurrences(of: #"^(\s*(re|fwd?|aw)\s*:\s*)+"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func browserOrigin(_ data: Data?) -> URL? {
        guard let data,
              let info = try? NSKeyedUnarchiver.unarchivedObject(
                ofClasses: [NSDictionary.self, NSString.self, NSNumber.self, NSArray.self, NSData.self, NSDate.self, NSURL.self, NSNull.self],
                from: data) as? [String: Any],
              let origin = info["notificationOrigin"] as? String else { return nil }
        return URL(string: origin)
    }

    private static func isDomain(_ text: String) -> Bool {
        text.range(of: #"^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
