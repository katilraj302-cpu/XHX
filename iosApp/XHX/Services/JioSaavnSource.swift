import Foundation

/// JioSaavn backend (source of the original Dial install's Indian catalogue).
/// Uses the community `saavn.dev` bridges; tries a couple of hosts for resilience.
final class JioSaavnSource: MusicSource {
    let id = SourceID.jiosaavn
    let displayName = "JioSaavn"
    let accentHex: UInt32 = 0x2BC5B4

    private let hosts = [
        "https://saavn.dev/api",
        "https://jiosaavn-api.vercel.app/api",
    ]

    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 18
        c.httpAdditionalHeaders = ["Accept": "application/json"]
        return URLSession(configuration: c)
    }()

    // MARK: MusicSource

    func search(_ query: String, limit: Int) async throws -> [YTTrack] {
        guard let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return [] }
        var lastError: Error = StreamError.decoding
        for host in hosts {
            do {
                guard let url = URL(string: "\(host)/search/songs?query=\(q)&limit=\(limit)") else { continue }
                let (data, resp) = try await session.data(from: url)
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { continue }
                let json = try JSONSerialization.jsonObject(with: data)
                let tracks = Self.songs(from: json).compactMap(Self.track(from:))
                if !tracks.isEmpty { return tracks }
            } catch { lastError = error }
        }
        throw lastError
    }

    func resolveAudio(rawID: String) async throws -> PlayableAudio {
        var lastError: Error = StreamError.noFormats
        for host in hosts {
            do {
                guard let url = URL(string: "\(host)/songs/\(rawID)") else { continue }
                let (data, resp) = try await session.data(from: url)
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { continue }
                let json = try JSONSerialization.jsonObject(with: data)
                guard let song = Self.songs(from: json).first,
                      let link = Self.downloadURL(song), let u = URL(string: link) else { continue }
                return PlayableAudio(url: u, mimeType: "audio/mpeg", bitrate: 320_000,
                                     approxDuration: Self.num(song["duration"]))
            } catch { lastError = error }
        }
        throw lastError
    }

    // MARK: Parsing

    private static func songs(from json: Any) -> [[String: Any]] {
        guard let root = json as? [String: Any] else { return [] }
        if let data = root["data"] as? [String: Any] {
            if let results = data["results"] as? [[String: Any]] { return results }
            if data["id"] != nil { return [data] }            // single-song endpoint
        }
        if let results = root["results"] as? [[String: Any]] { return results }
        if let data = root["data"] as? [[String: Any]] { return data }
        if root["id"] != nil { return [root] }
        return []
    }

    private static func track(from s: [String: Any]) -> YTTrack? {
        guard let raw = (s["id"] as? String) ?? (s["id"] as? NSNumber)?.stringValue else { return nil }
        let name = (s["name"] as? String) ?? (s["title"] as? String) ?? "Unknown"
        return YTTrack(
            id: "\(SourceID.jiosaavn):\(raw)",
            title: decode(name),
            artist: decode(artist(s)),
            duration: num(s["duration"]),
            thumbnail: imageURL(s)
        )
    }

    private static func artist(_ s: [String: Any]) -> String {
        if let a = s["artists"] as? [String: Any] {
            if let p = a["primary"] as? [[String: Any]], !p.isEmpty {
                return p.compactMap { $0["name"] as? String }.joined(separator: ", ")
            }
            if let all = a["all"] as? [[String: Any]], !all.isEmpty {
                return all.compactMap { $0["name"] as? String }.joined(separator: ", ")
            }
        }
        if let p = s["primaryArtists"] as? String { return p }
        if let p = s["primaryArtists"] as? [[String: Any]] {
            return p.compactMap { $0["name"] as? String }.joined(separator: ", ")
        }
        if let sub = s["subtitle"] as? String { return sub }
        return ""
    }

    private static func imageURL(_ s: [String: Any]) -> URL? {
        if let img = s["image"] as? [[String: Any]] { return bestURL(img) }
        if let img = s["image"] as? String { return URL(string: img) }
        if let img = s["images"] as? [[String: Any]] { return bestURL(img) }
        return nil
    }

    private static func downloadURL(_ s: [String: Any]) -> String? {
        for key in ["downloadUrl", "downloadUrls", "downloadLinks"] {
            if let arr = s[key] as? [[String: Any]], let best = bestLink(arr) { return best }
        }
        if let arr = s["downloadUrl"] as? [String], let last = arr.last { return last }
        return nil
    }

    private static func bestURL(_ arr: [[String: Any]]) -> URL? {
        let sorted = arr.sorted { qualityScore($0["quality"] as? String) < qualityScore($1["quality"] as? String) }
        guard let last = sorted.last else { return nil }
        if let u = last["url"] as? String { return URL(string: u) }
        if let u = last["link"] as? String { return URL(string: u) }
        return nil
    }

    private static func bestLink(_ arr: [[String: Any]]) -> String? {
        let sorted = arr.sorted { qualityScore($0["quality"] as? String) < qualityScore($1["quality"] as? String) }
        guard let last = sorted.last else { return nil }
        return (last["url"] as? String) ?? (last["link"] as? String)
    }

    private static func qualityScore(_ q: String?) -> Int {
        guard let q = q else { return 0 }
        let digits = q.prefix { $0.isNumber }
        return Int(digits) ?? 0
    }

    private static func num(_ any: Any?) -> Double {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s) ?? 0 }
        return 0
    }

    private static func decode(_ s: String) -> String {
        s.replacingOccurrences(of: "&quot;", with: "\"")
         .replacingOccurrences(of: "&#039;", with: "'")
         .replacingOccurrences(of: "&apos;", with: "'")
         .replacingOccurrences(of: "&amp;", with: "&")
         .replacingOccurrences(of: "&lt;", with: "<")
         .replacingOccurrences(of: "&gt;", with: ">")
    }
}
