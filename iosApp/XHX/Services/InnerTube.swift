import Foundation

// MARK: - Models

struct YTTrack: Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let duration: TimeInterval
    let thumbnail: URL?
    var isLive = false
}

struct YTPlaylist: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let thumbnail: URL?
    var trackCount: Int = 0
}

/// One titled carousel on the Home page ("Quick picks", "Listen again", …).
struct HomeShelf: Identifiable {
    let id: String
    let title: String
    let playlists: [YTPlaylist]
    let tracks: [YTTrack]
}

/// A mood / genre button from the Explore page.
struct ExploreCategory: Identifiable, Hashable {
    let id: String
    let title: String
    let browseId: String
    let params: String?
}

struct PlayableAudio {
    let url: URL
    let mimeType: String
    let bitrate: Int
    let approxDuration: TimeInterval
}

enum StreamError: LocalizedError {
    case http(Int)
    case noFormats
    case cipherFailed
    case blocked(String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .http(let c): return "HTTP \(c)"
        case .noFormats: return "No playable audio formats"
        case .cipherFailed: return "Could not decipher stream URL"
        case .blocked(let why): return "Playback blocked: \(why)"
        case .decoding: return "Bad response"
        }
    }
}

// MARK: - InnerTube client

/// Minimal InnerTube (youtubei/v1) client for YouTube Music.
/// Tries several clients and picks the first that returns a playable audio URL.
final class InnerTube {

    static let shared = InnerTube()

    private let session: URLSession
    private let base = "https://music.youtube.com/youtubei/v1"
    private let apiKey = "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"

    /// (clientName, nameId, version, userAgent)
    private let playerClients: [(String, Int, String, String)] = [
        ("ANDROID_VR", 28, "1.60.19",
         "com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12; en_US; Quest 3) gzip"),
        ("IOS_MUSIC", 26, "6.42.1",
         "com.google.ios.youtubemusic/6.42.1 (iPhone15,3; U; CPU iOS 17_5 like Mac OS X)"),
        ("ANDROID_MUSIC", 21, "7.27.52",
         "com.google.android.apps.youtube.music/7.27.52 (Linux; U; Android 14) gzip"),
        ("WEB_REMIX", 67, "1.20240701.01.00", "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"),
    ]

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.httpAdditionalHeaders = ["Accept-Language": "en-US,en;q=0.9"]
        session = URLSession(configuration: cfg)
    }

    // MARK: Public API

    func search(_ query: String, limit: Int = 30) async throws -> [YTTrack] {
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "query": query,
            "params": "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D", // songs filter
        ]
        let json = try await post("search", body: body, nameId: 67, version: "1.20240701.01.00")
        return Self.parseTracks(json, limit: limit)
    }

    func homeShelves() async throws -> (playlists: [YTPlaylist], tracks: [YTTrack]) {
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "browseId": "FEmusic_home",
        ]
        let json = try await post("browse", body: body, nameId: 67, version: "1.20240701.01.00")
        let tracks = Self.parseTracks(json, limit: 24)
        let playlists = Self.parsePlaylists(json)
        return (playlists, tracks)
    }

    /// Home page as a list of titled shelves, mirroring the real Dial home.
    func homeFeed() async throws -> [HomeShelf] {
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "browseId": "FEmusic_home",
        ]
        let json = try await post("browse", body: body, nameId: 67, version: "1.20240701.01.00")
        var shelves: [HomeShelf] = []
        Self.walk(json) { obj in
            guard let carousel = obj["musicCarouselShelfRenderer"] as? [String: Any] else { return }
            let title = Self.headerTitle(carousel)
            var tracks: [YTTrack] = []
            var playlists: [YTPlaylist] = []
            if let contents = carousel["contents"] as? [[String: Any]] {
                for item in contents {
                    if let r = item["musicResponsiveListItemRenderer"] as? [String: Any],
                       let t = Self.track(from: r) {
                        tracks.append(t)
                    } else if let r = item["musicTwoRowItemRenderer"] as? [String: Any],
                              let p = Self.playlist(from: r) {
                        playlists.append(p)
                    }
                }
            }
            guard !tracks.isEmpty || !playlists.isEmpty else { return }
            let key = title.isEmpty ? (playlists.first?.id ?? tracks.first?.id ?? UUID().uuidString) : title
            shelves.append(HomeShelf(id: key, title: title, playlists: playlists, tracks: tracks))
        }
        // de-duplicate shelves with the same title, keep order
        var seen = Set<String>()
        return shelves.filter { seen.insert($0.id).inserted }
    }

    /// Load the songs inside a playlist / album (browseId from a two-row item).
    func playlistTracks(browseId: String) async throws -> [YTTrack] {
        let id = browseId.hasPrefix("VL") ? browseId : "VL" + browseId
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "browseId": id,
        ]
        let json = try await post("browse", body: body, nameId: 67, version: "1.20240701.01.00")
        return Self.parseTracks(json, limit: 300)
    }

    // MARK: Explore — moods & genres

    /// The "Moods & moments" / "Genres" navigation buttons on YouTube Music.
    func moodGenres() async throws -> [ExploreCategory] {
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "browseId": "FEmusic_moods_and_genres",
        ]
        let json = try await post("browse", body: body, nameId: 67, version: "1.20240701.01.00")
        var out: [ExploreCategory] = []
        var seen = Set<String>()
        Self.walk(json) { obj in
            guard let nav = obj["musicNavigationButtonRenderer"] as? [String: Any] else { return }
            let title = Self.runsText((nav["buttonText"] as? [String: Any])?["runs"])
            guard !title.isEmpty,
                  let cmd = nav["clickCommand"] as? [String: Any],
                  let ep = cmd["browseEndpoint"] as? [String: Any],
                  let bid = ep["browseId"] as? String else { return }
            let params = ep["params"] as? String
            let key = bid + (params ?? "")
            guard seen.insert(key).inserted else { return }
            out.append(ExploreCategory(id: key, title: title, browseId: bid, params: params))
        }
        return out
    }

    /// Contents of a mood / genre category (playlists, and sometimes tracks).
    func browseItems(browseId: String, params: String?) async throws -> (tracks: [YTTrack], playlists: [YTPlaylist]) {
        var body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "browseId": browseId,
        ]
        if let p = params { body["params"] = p }
        let json = try await post("browse", body: body, nameId: 67, version: "1.20240701.01.00")
        return (Self.parseTracks(json, limit: 100), Self.parsePlaylists(json))
    }

    /// A YouTube Music "radio" (auto-mix) seeded by a song — Dial's Start radio.
    func radio(forVideoId id: String) async throws -> [YTTrack] {
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "videoId": id,
            "playlistId": "RDAMVM" + id,
            "isAudioOnly": true,
        ]
        let json = try await post("next", body: body, nameId: 67, version: "1.20240701.01.00")
        return Self.parsePanelTracks(json)
    }

    // MARK: Search scopes

    /// A YouTube Music search filter (Songs / Albums / Playlists).
    enum Scope: String, CaseIterable {
        case songs, albums, playlists

        static func params(for scope: Scope) -> String {
            switch scope {
            case .songs:     return "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D"
            case .albums:    return "EgWKAQIYAWoKEAkQChAFEAMQBA%3D%3D"
            case .playlists: return "EgWKAQIoAWoKEAkQChAFEAMQBA%3D%3D"
            }
        }
    }

    /// A scoped YouTube Music search returning songs and/or playlists.
    func searchScoped(_ query: String, scope: Scope) async throws -> (tracks: [YTTrack], playlists: [YTPlaylist]) {
        let body: [String: Any] = [
            "context": ["client": webRemixClient()],
            "query": query,
            "params": Self.Scope.params(for: scope),
        ]
        let json = try await post("search", body: body, nameId: 67, version: "1.20240701.01.00")
        return (Self.parseTracks(json, limit: 40), Self.parsePlaylists(json))
    }

    /// Resolves a videoId to a playable audio URL.
    func resolveAudio(videoId: String) async throws -> PlayableAudio {
        var lastError: Error = StreamError.noFormats
        for (name, nameId, version, ua) in playerClients {
            do {
                let body: [String: Any] = [
                    "context": ["client": clientContext(name: name, version: version)],
                    "videoId": videoId,
                    "contentCheckOk": true,
                    "racyCheckOk": true,
                ]
                let json = try await post("player", body: body, nameId: nameId, version: version, userAgent: ua)

                if let status = json["playabilityStatus"] as? [String: Any],
                   let s = status["status"] as? String, s != "OK" {
                    let reason = (status["reason"] as? String) ?? s
                    lastError = StreamError.blocked(reason)
                    continue
                }
                if let formats = Self.audioFormats(json),
                   let best = try? await pickBest(formats, userAgent: ua) {
                    return best
                }
                lastError = StreamError.noFormats
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    // MARK: Requests

    private func post(_ path: String, body: [String: Any], nameId: Int, version: String, userAgent: String? = nil) async throws -> [String: Any] {
        var req = URLRequest(url: URL(string: "\(base)/\(path)?key=\(apiKey)&prettyPrint=false")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("https://music.youtube.com", forHTTPHeaderField: "Origin")
        req.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
        req.setValue(String(nameId), forHTTPHeaderField: "X-YouTube-Client-Name")
        req.setValue(version, forHTTPHeaderField: "X-YouTube-Client-Version")
        if let ua = userAgent {
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
        } else {
            req.setValue(Self.webUA, forHTTPHeaderField: "User-Agent")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw StreamError.decoding }
        guard (200..<300).contains(http.statusCode) else { throw StreamError.http(http.statusCode) }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw StreamError.decoding
        }
        return json
    }

    private func pickBest(_ formats: [[String: Any]], userAgent: String) async throws -> PlayableAudio? {
        // Prefer m4a/AAC (native on iOS), then the bitrate closest to the
        // user's chosen quality, with a direct url.
        let target = AudioQuality.current.targetBitrate
        let sorted = formats.sorted { a, b in
            let am = (a["mimeType"] as? String) ?? ""
            let bm = (b["mimeType"] as? String) ?? ""
            let amp4 = am.contains("mp4") ? 1 : 0
            let bmp4 = bm.contains("mp4") ? 1 : 0
            if amp4 != bmp4 { return amp4 > bmp4 }
            let ab = (a["bitrate"] as? Int) ?? 0
            let bb = (b["bitrate"] as? Int) ?? 0
            let ad = abs(ab - target)
            let bd = abs(bb - target)
            if ad != bd { return ad < bd }
            return ab > bb
        }
        for f in sorted {
            if let urlStr = f["url"] as? String, let url = URL(string: urlStr) {
                return PlayableAudio(
                    url: url,
                    mimeType: (f["mimeType"] as? String) ?? "audio/mp4",
                    bitrate: (f["bitrate"] as? Int) ?? 0,
                    approxDuration: Self.doubleValue(f["approxDurationMs"]).map { $0 / 1000.0 } ?? 0
                )
            }
            if let cipher = f["signatureCipher"] as? String,
               let decoded = try? await decipherCipher(cipher, userAgent: userAgent) {
                return PlayableAudio(
                    url: decoded,
                    mimeType: (f["mimeType"] as? String) ?? "audio/mp4",
                    bitrate: (f["bitrate"] as? Int) ?? 0,
                    approxDuration: Self.doubleValue(f["approxDurationMs"]).map { $0 / 1000.0 } ?? 0
                )
            }
        }
        return nil
    }

    // MARK: Signature / n-param

    private func decipherCipher(_ cipher: String, userAgent: String) async throws -> URL? {
        guard let q = URLComponents(string: "https://x/?" + cipher),
              let items = q.queryItems else { return nil }
        var url: String?
        var sig: String?
        var sp: String?
        var n: String?
        for it in items {
            switch it.name {
            case "url": url = it.value
            case "s": sig = it.value
            case "sp": sp = it.value
            case "n": n = it.value
            default: break
            }
        }
        guard let baseURL = url else { return nil }
        var finalURL = baseURL

        if let signature = sig {
            let js = try await fetchPlayerJS(userAgent: userAgent)
            let transform = JSParser.signatureTransform(js)
            let decoded = transform(signature)
            let param = sp ?? "signature"
            finalURL = Self.replaceQuery(finalURL, param, decoded)
        }
        if let nn = n, let comps = URLComponents(string: finalURL),
           let nVal = comps.queryItems?.first(where: { $0.name == "n" })?.value {
            let js = try await fetchPlayerJS(userAgent: userAgent)
            finalURL = Self.replaceQuery(finalURL, "n", JSParser.nTransform(js, nVal))
            _ = nn
        }
        return URL(string: finalURL)
    }

    private var playerJS: String?
    private func fetchPlayerJS(userAgent: String) async throws -> String {
        if let cached = playerJS { return cached }
        // Fetch the base page to find the player JS URL.
        var req = URLRequest(url: URL(string: "https://music.youtube.com/")!)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, _) = try await session.data(for: req)
        let html = String(data: data, encoding: .utf8) ?? ""
        guard let jsPath = JSParser.findPlayerJS(html) else { throw StreamError.cipherFailed }
        var jsReq = URLRequest(url: URL(string: jsPath.hasPrefix("http") ? jsPath : "https://music.youtube.com\(jsPath)")!)
        jsReq.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (jsData, _) = try await session.data(for: jsReq)
        guard let js = String(data: jsData, encoding: .utf8) else { throw StreamError.cipherFailed }
        playerJS = js
        return js
    }

    // MARK: Contexts

    private func webRemixClient() -> [String: Any] {
        [
            "clientName": "WEB_REMIX",
            "clientVersion": "1.20240701.01.00",
            "hl": "en", "gl": "IN",
            "userAgent": Self.webUA,
        ]
    }

    private func clientContext(name: String, version: String) -> [String: Any] {
        var c: [String: Any] = ["clientName": name, "clientVersion": version, "hl": "en", "gl": "IN"]
        switch name {
        case "ANDROID_VR":
            c["deviceMake"] = "Oculus"
            c["deviceModel"] = "Quest 3"
            c["androidSdkVersion"] = 32
            c["osName"] = "Android"
            c["osVersion"] = "12"
        case "ANDROID_MUSIC":
            c["androidSdkVersion"] = 34
            c["osName"] = "Android"
            c["osVersion"] = "14"
        case "IOS_MUSIC":
            c["deviceMake"] = "Apple"
            c["deviceModel"] = "iPhone15,3"
            c["osName"] = "iPhone"
            c["osVersion"] = "17.5.1"
        default:
            c["userAgent"] = Self.webUA
        }
        return c
    }

    static let webUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"

    // MARK: Parsing helpers

    static func audioFormats(_ json: [String: Any]) -> [[String: Any]]? {
        guard let sd = json["streamingData"] as? [String: Any] else { return nil }
        var all: [[String: Any]] = []
        if let adaptive = sd["adaptiveFormats"] as? [[String: Any]] { all += adaptive }
        if let formats = sd["formats"] as? [[String: Any]] { all += formats }
        let audio = all.filter { (($0["mimeType"] as? String) ?? "").hasPrefix("audio") }
        return audio.isEmpty ? nil : audio
    }

    static func replaceQuery(_ urlString: String, _ name: String, _ value: String) -> String {
        guard var comps = URLComponents(string: urlString) else { return urlString }
        var items = comps.queryItems ?? []
        if let idx = items.firstIndex(where: { $0.name == name }) {
            items[idx] = URLQueryItem(name: name, value: value)
        } else {
            items.append(URLQueryItem(name: name, value: value))
        }
        comps.queryItems = items
        return comps.string ?? urlString
    }

    static func doubleValue(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String { return Double(s) }
        return nil
    }

    static func parseTracks(_ json: [String: Any], limit: Int) -> [YTTrack] {
        var found: [YTTrack] = []
        walk(json) { obj in
            guard let renderer = obj["musicResponsiveListItemRenderer"] as? [String: Any] else { return }
            if let t = track(from: renderer) { found.append(t) }
        }
        // de-duplicate by id, keep order
        var seen = Set<String>()
        return found.filter { seen.insert($0.id).inserted }.prefix(limit).map { $0 }
    }

    /// Tracks from a `playlistPanelRenderer` (the radio / "next" panel).
    static func parsePanelTracks(_ json: [String: Any]) -> [YTTrack] {
        var found: [YTTrack] = []
        walk(json) { obj in
            guard let p = obj["playlistPanelVideoRenderer"] as? [String: Any],
                  let vid = p["videoId"] as? String else { return }
            let title = runsText((p["title"] as? [String: Any])?["runs"])
            guard !title.isEmpty else { return }
            let artist = runsText((p["longBylineText"] as? [String: Any])?["runs"])
            let durStr = runsText((p["lengthText"] as? [String: Any])?["runs"])
            found.append(YTTrack(id: "youtube:" + vid, title: title,
                                 artist: artist.isEmpty ? "YouTube Music" : artist,
                                 duration: parseDuration(durStr),
                                 thumbnail: thumbnailURL(p)))
        }
        var seen = Set<String>()
        return found.filter { seen.insert($0.id).inserted }
    }

    static func track(from renderer: [String: Any]) -> YTTrack? {
        var videoId: String?
        if let w = renderer["playlistItemData"] as? [String: Any] { videoId = w["videoId"] as? String }
        if videoId == nil {
            videoId = firstVideoId(renderer)
        }
        guard let id = videoId else { return nil }
        let columns = flexibleColumns(renderer)
        let title = columns.first?.text
        let artist = columns.dropFirst().first?.text ?? ""
        let durationText = columns.last(where: { $0.isDuration })?.text ?? ""
        let duration = parseDuration(durationText)
        let thumb = thumbnailURL(renderer)
        let live = columns.contains { $0.text.lowercased().contains("live") }
        return YTTrack(id: id, title: title ?? "Unknown", artist: artist, duration: duration, thumbnail: thumb, isLive: live)
    }

    static func parsePlaylists(_ json: [String: Any]) -> [YTPlaylist] {        var out: [YTPlaylist] = []
        walk(json) { obj in
            guard let r = obj["musicTwoRowItemRenderer"] as? [String: Any] else { return }
            if let p = playlist(from: r) { out.append(p) }
        }
        return out
    }

    static func playlist(from r: [String: Any]) -> YTPlaylist? {
        let cols = flexibleColumns(r)
        guard let title = cols.first?.text else { return nil }
        var browseId: String?
        walk(r) { o in
            if let id = o["browseId"] as? String, browseId == nil { browseId = id }
        }
        return YTPlaylist(id: browseId ?? UUID().uuidString, title: title,
                          subtitle: cols.dropFirst().first?.text ?? "", thumbnail: thumbnailURL(r))
    }

    /// Joined text of a `runs` array ([{ "text": "…" }, …]).
    static func runsText(_ runs: Any?) -> String {
        guard let runs = runs as? [[String: Any]] else { return "" }
        return runs.compactMap { $0["text"] as? String }.joined()
    }

    /// Title of a carousel shelf header, if present.
    static func headerTitle(_ carousel: [String: Any]) -> String {
        var title = ""
        if let header = carousel["header"] as? [String: Any] {
            walk(header) { o in
                guard title.isEmpty,
                      let r = o["musicCarouselShelfBasicHeaderRenderer"] as? [String: Any],
                      let t = r["title"] as? [String: Any],
                      let runs = t["runs"] as? [[String: Any]] else { return }
                title = runs.compactMap { $0["text"] as? String }.joined()
            }
        }
        return title
    }

    struct Column { let text: String; let isDuration: Bool }

    static func flexibleColumns(_ obj: [String: Any]) -> [Column] {
        var out: [Column] = []
        guard let cols = obj["flexColumns"] as? [[String: Any]] else { return out }
        for c in cols {
            guard let r = c["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
                  let text = r["text"] as? [String: Any],
                  let runs = text["runs"] as? [[String: Any]] else { continue }
            let joined = runs.compactMap { $0["text"] as? String }.joined()
            let isDuration = joined.contains(":") && joined.count <= 6 && joined.allSatisfy { $0.isNumber || $0 == ":" }
            out.append(Column(text: joined, isDuration: isDuration))
        }
        return out
    }

    static func thumbnailURL(_ obj: [String: Any]) -> URL? {
        var url: URL?
        walk(obj) { o in
            guard url == nil,
                  let thumbs = o["thumbnails"] as? [[String: Any]],
                  let last = thumbs.last,
                  let s = last["url"] as? String else { return }
            url = URL(string: s.hasPrefix("//") ? "https:" + s : s)
        }
        return url
    }

    static func firstVideoId(_ obj: [String: Any]) -> String? {
        var id: String?
        walk(obj) { o in
            if id == nil, let vid = o["videoId"] as? String { id = vid }
        }
        return id
    }

    static func parseDuration(_ s: String) -> TimeInterval {
        let parts = s.split(separator: ":").compactMap { Int($0) }
        guard !parts.isEmpty else { return 0 }
        return parts.reduce(0) { $0 * 60 + Double($1) }
    }

    /// Depth-first walk over all dictionaries in a JSON tree.
    static func walk(_ any: Any, _ visit: ([String: Any]) -> Void) {
        if let dict = any as? [String: Any] {
            visit(dict)
            for (_, v) in dict { walk(v, visit) }
        } else if let arr = any as? [Any] {
            for v in arr { walk(v, visit) }
        }
    }
}
