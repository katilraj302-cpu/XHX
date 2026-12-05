import Foundation

/// Synced (LRC) or plain lyrics, fetched from LRCLIB (no auth required).
struct Lyrics {
    let plain: String?
    let synced: String?
    let source: String

    struct Line: Identifiable {
        let id = UUID()
        let time: Double
        let text: String
    }

    var isSynced: Bool { !(synced ?? "").isEmpty }
    var hasContent: Bool { !(synced ?? "").isEmpty || !(plain ?? "").isEmpty }

    /// Parse a `[mm:ss.xx] text` LRC blob into timestamped lines.
    var lines: [Line] { Self.parseLRC(synced ?? "") }

    static func parseLRC(_ lrc: String) -> [Line] {
        var out: [Line] = []
        for raw in lrc.split(separator: "\n") {
            let s = String(raw)
            guard let close = s.firstIndex(of: "]") else { continue }
            let stamp = s[s.index(after: s.startIndex)..<close]
            let text = String(s[s.index(after: close)...]).trimmingCharacters(in: .whitespaces)
            let parts = stamp.split(separator: ":")
            guard parts.count == 2, let m = Double(parts[0]) else { continue }
            let seconds = parts[1].replacingOccurrences(of: ",", with: ".")
            guard let sec = Double(seconds) else { continue }
            out.append(Line(time: m * 60 + sec, text: text))
        }
        return out.sorted { $0.time < $1.time }
    }
}

final class LyricsService {
    static let shared = LyricsService()

    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        return URLSession(configuration: c)
    }()

    /// Exact match first (artist + title + duration), then fuzzy search.
    func fetch(title: String, artist: String, duration: Double) async -> Lyrics? {
        if let exact = await get(title: title, artist: artist, duration: duration) { return exact }
        if let hit = await search("\(artist) \(title)") { return hit }
        return nil
    }

    private func get(title: String, artist: String, duration: Double) async -> Lyrics? {
        var comps = URLComponents(string: "https://lrclib.net/api/get")
        comps?.queryItems = [
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "duration", value: String(Int(duration))),
        ]
        guard let url = comps?.url else { return nil }
        return await decode(url, source: "LRCLIB")
    }

    private func search(_ q: String) async -> Lyrics? {
        var comps = URLComponents(string: "https://lrclib.net/api/search")
        comps?.queryItems = [URLQueryItem(name: "q", value: q)]
        guard let url = comps?.url,
              let (data, _) = try? await session.data(from: url),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        for item in arr {
            let l = Lyrics(plain: item["plainLyrics"] as? String,
                           synced: item["syncedLyrics"] as? String, source: "LRCLIB")
            if l.hasContent { return l }
        }
        return nil
    }

    private func decode(_ url: URL, source: String) async -> Lyrics? {
        guard let (data, resp) = try? await session.data(from: url),
              let http = resp as? HTTPURLResponse, http.statusCode == 200,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let l = Lyrics(plain: obj["plainLyrics"] as? String,
                       synced: obj["syncedLyrics"] as? String, source: source)
        return l.hasContent ? l : nil
    }
}
