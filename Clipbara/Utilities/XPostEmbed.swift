import Foundation

/// Post text for X links.
///
/// LinkPresentation's title for an X post is the author and the like and
/// reply counts, not what the post says. X's public oEmbed endpoint returns
/// the text, so link cards for posts ask it instead.
enum XPostEmbed {
    private static let hosts: Set<String> = [
        "x.com", "www.x.com", "mobile.x.com",
        "twitter.com", "www.twitter.com", "mobile.twitter.com",
    ]

    /// `https://x.com/<user>/status/<id>`, with or without a trailing
    /// `/photo/1` or query.
    static func isPost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased(), hosts.contains(host) else { return false }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count >= 3, parts[1].lowercased() == "status" else { return false }
        return !parts[2].isEmpty && parts[2].allSatisfy(\.isNumber)
    }

    static func endpoint(for post: URL) -> URL? {
        var components = URLComponents(string: "https://publish.x.com/oembed")
        components?.queryItems = [
            URLQueryItem(name: "url", value: post.absoluteString),
            URLQueryItem(name: "omit_script", value: "1"),
            URLQueryItem(name: "dnt", value: "1"),
        ]
        return components?.url
    }

    struct Response: Decodable {
        let authorName: String?
        let html: String?

        enum CodingKeys: String, CodingKey {
            case authorName = "author_name"
            case html
        }
    }

    /// "Author: post text", or nil when the response has no text.
    static func title(from data: Data) -> String? {
        guard let response = try? JSONDecoder().decode(Response.self, from: data),
              let html = response.html,
              let text = postText(fromHTML: html) else { return nil }
        if let author = response.authorName?.trimmingCharacters(in: .whitespaces), !author.isEmpty {
            return "\(author): \(text)"
        }
        return text
    }

    /// The text of the `<p>` in X's embed markup, without tags, entities or
    /// the trailing `pic.twitter.com` and `t.co` links.
    static func postText(fromHTML html: String) -> String? {
        guard let open = html.range(of: "<p"),
              let start = html.range(of: ">", range: open.upperBound..<html.endIndex),
              let end = html.range(of: "</p>", range: start.upperBound..<html.endIndex) else { return nil }
        var text = String(html[start.upperBound..<end.lowerBound])
        text = text.replacingOccurrences(of: "<br>", with: "\n")
        text = text.replacingOccurrences(of: "<br/>", with: "\n")
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = decodeEntities(text)
        // Media and quoted links at the end are noise on a card.
        text = text.replacingOccurrences(
            of: "(\\s*(https?://t\\.co/\\S+|pic\\.(twitter|x)\\.com/\\S+))+\\s*$",
            with: "",
            options: .regularExpression
        )
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private static let namedEntities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'",
        "nbsp": " ", "mdash": "\u{2014}", "ndash": "\u{2013}", "hellip": "\u{2026}",
    ]

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            if text[index] == "&",
               let semicolon = text[index...].prefix(10).firstIndex(of: ";") {
                let name = String(text[text.index(after: index)..<semicolon])
                if let decoded = decode(entity: name) {
                    result += decoded
                    index = text.index(after: semicolon)
                    continue
                }
            }
            result.append(text[index])
            index = text.index(after: index)
        }
        return result
    }

    private static func decode(entity name: String) -> String? {
        if let named = namedEntities[name] { return named }
        guard name.hasPrefix("#") else { return nil }
        let digits = name.dropFirst()
        let value: UInt32? = digits.first == "x" || digits.first == "X"
            ? UInt32(digits.dropFirst(), radix: 16)
            : UInt32(digits)
        return value.flatMap(Unicode.Scalar.init).map { String(Character($0)) }
    }
}
