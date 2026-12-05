import Foundation

struct PodcastShow: Identifiable, Hashable {
    let id: String
    let name: String
    let artist: String
    let artwork: URL?
    let feed: String?
}

struct PodcastEpisode: Identifiable, Hashable {
    let id: String
    let title: String
    let date: String
    let audio: URL?
    let duration: Double
}

/// Podcasts via the public iTunes Search API + RSS feed parsing.
final class PodcastService {
    static let shared = PodcastService()

    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 18
        return URLSession(configuration: c)
    }()

    func search(_ query: String) async -> [PodcastShow] {
        guard let term = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://itunes.apple.com/search?media=podcast&entity=podcast&limit=25&term=\(term)") else { return [] }
        guard let (data, _) = try? await session.data(from: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = obj["results"] as? [[String: Any]] else { return [] }
        return results.compactMap { r in
            guard let name = r["collectionName"] as? String else { return nil }
            let id = (r["collectionId"] as? NSNumber)?.stringValue ?? name
            var art: URL?
            if let a = r["artworkUrl600"] as? String { art = URL(string: a) }
            return PodcastShow(id: id, name: name, artist: (r["artistName"] as? String) ?? "",
                               artwork: art, feed: r["feedUrl"] as? String)
        }
    }

    func episodes(feed: String) async -> [PodcastEpisode] {
        guard let url = URL(string: feed), let (data, _) = try? await session.data(from: url) else { return [] }
        return RSSParser().parse(data)
    }
}

// MARK: - Minimal RSS <item> parser

final class RSSParser: NSObject, XMLParserDelegate {
    private var episodes: [PodcastEpisode] = []
    private var current: [String: String] = [:]
    private var buffer = ""
    private var inItem = false

    func parse(_ data: Data) -> [PodcastEpisode] {
        let p = XMLParser(data: data)
        p.delegate = self
        p.parse()
        return episodes
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        buffer = ""
        if elementName == "item" { inItem = true; current = [:] }
        if inItem, elementName == "enclosure", let u = attributeDict["url"] {
            current["audio"] = u
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inItem { buffer += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        defer { buffer = "" }
        guard inItem else { return }
        let t = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        switch elementName {
        case "title":
            if current["title"] == nil { current["title"] = t }
        case "pubDate":
            current["date"] = t
        case "itunes:duration":
            current["duration"] = t
        case "item":
            let title = current["title"] ?? "Episode"
            let id = current["audio"] ?? title
            episodes.append(PodcastEpisode(
                id: id, title: title, date: current["date"] ?? "",
                audio: current["audio"].flatMap { URL(string: $0) },
                duration: Self.parseDuration(current["duration"] ?? "")))
            inItem = false
        default:
            break
        }
    }

    private static func parseDuration(_ s: String) -> Double {
        let parts = s.split(separator: ":").compactMap { Double($0) }
        switch parts.count {
        case 3: return parts[0] * 3600 + parts[1] * 60 + parts[2]
        case 2: return parts[0] * 60 + parts[1]
        case 1: return parts[0]
        default: return 0
        }
    }
}
