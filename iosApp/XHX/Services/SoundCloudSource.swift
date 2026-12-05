import Foundation

/// SoundCloud backend. Scrapes a public client_id from soundcloud.com, then uses
/// the v2 API for search and progressive-stream resolution.
final class SoundCloudSource: MusicSource {
    let id = SourceID.soundcloud
    let displayName = "SoundCloud"
    let accentHex: UInt32 = 0xFF5500

    private let base = "https://api-v2.soundcloud.com"
    private var clientID: String?

    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 18
        c.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"]
        return URLSession(configuration: c)
    }()

    // MARK: MusicSource

    func search(_ query: String, limit: Int) async throws -> [YTTrack] {
        guard let cid = await ensureClientID(),
              let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(base)/search/tracks?q=\(q)&client_id=\(cid)&limit=\(limit)&app_locale=en") else { return [] }
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw StreamError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let collection = obj["collection"] as? [[String: Any]] else { return [] }
        return collection.compactMap { Self.track(from: $0) }
    }

    func resolveAudio(rawID: String) async throws -> PlayableAudio {
        guard let cid = await ensureClientID() else { throw StreamError.blocked("SoundCloud client_id nahi mila") }
        guard let url = URL(string: "\(base)/tracks/\(rawID)?client_id=\(cid)") else { throw StreamError.decoding }
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw StreamError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw StreamError.decoding }
        if let policy = obj["policy"] as? String, policy.uppercased() == "BLOCK" { throw StreamError.blocked("Track blocked") }
        guard let media = obj["media"] as? [String: Any],
              let transcodings = media["transcodings"] as? [[String: Any]], !transcodings.isEmpty else {
            throw StreamError.noFormats
        }
        let progressive = transcodings.first { (($0["format"] as? [String: Any])?["protocol"] as? String) == "progressive" } ?? transcodings[0]
        guard let tURL = progressive["url"] as? String else { throw StreamError.noFormats }
        let sep = tURL.contains("?") ? "&" : "?"
        guard let tu = URL(string: tURL + sep + "client_id=\(cid)") else { throw StreamError.noFormats }
        let (tData, tResp) = try await session.data(from: tu)
        guard let th = tResp as? HTTPURLResponse, (200..<300).contains(th.statusCode),
              let tObj = try JSONSerialization.jsonObject(with: tData) as? [String: Any],
              let stream = tObj["url"] as? String, let streamURL = URL(string: stream) else {
            throw StreamError.noFormats
        }
        let dur = ((obj["duration"] as? NSNumber)?.doubleValue ?? 0) / 1000
        return PlayableAudio(url: streamURL, mimeType: "audio/mpeg", bitrate: 128_000, approxDuration: dur)
    }

    // MARK: client_id scraping

    private func ensureClientID() async -> String? {
        if let c = clientID { return c }
        guard let html = await fetchString("https://soundcloud.com/") else { return nil }
        let scripts = matches(in: html, pattern: #"src="(https://a-v2\.sndcdn\.com/assets/[^"]+\.js)""#)
        for s in scripts.reversed() {
            if let js = await fetchString(s) {
                if let cid = firstMatch(in: js, pattern: #"client_id[:=]"([0-9a-zA-Z]{32})""#) {
                    clientID = cid
                    return cid
                }
            }
        }
        if let cid = firstMatch(in: html, pattern: #"client_id[:=]"([0-9a-zA-Z]{32})""#) {
            clientID = cid
            return cid
        }
        return nil
    }

    private func fetchString(_ url: String) async -> String? {
        guard let u = URL(string: url), let (data, _) = try? await session.data(from: u) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    // MARK: Parsing helpers

    private static func track(from s: [String: Any]) -> YTTrack? {
        guard let raw = (s["id"] as? NSNumber)?.stringValue ?? (s["id"] as? String) else { return nil }
        let title = (s["title"] as? String) ?? "Unknown"
        let artist = ((s["user"] as? [String: Any])?["username"] as? String) ?? ""
        let ms = (s["duration"] as? NSNumber)?.doubleValue ?? 0
        var art: URL?
        if let a = s["artwork_url"] as? String {
            art = URL(string: a.replacingOccurrences(of: "-large", with: "-t500x500"))
        }
        return YTTrack(id: "\(SourceID.soundcloud):\(raw)", title: title, artist: artist,
                       duration: ms / 1000, thumbnail: art)
    }

    private func firstMatch(in text: String, pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = re.firstMatch(in: text, range: range), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    private func matches(in text: String, pattern: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return re.matches(in: text, range: range).compactMap { m in
            guard m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }
}
