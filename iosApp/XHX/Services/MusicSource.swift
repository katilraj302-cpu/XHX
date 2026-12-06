import Foundation

/// A pluggable music backend, mirroring Dial's `data/sources` layer.
///
/// Track ids are namespaced as `"<source>:<rawId>"`; a bare id means YouTube.
/// New sources (JioSaavn, SoundCloud, …) just implement `MusicSource` and get
/// registered — search, playback and downloads all route through the registry.
protocol MusicSource: AnyObject {
    var id: String { get }          // "youtube", "jiosaavn", …
    var displayName: String { get } // "YouTube Music", "JioSaavn", …
    var accentHex: UInt32 { get }
    func search(_ query: String, limit: Int) async throws -> [YTTrack]
    func resolveAudio(rawID: String) async throws -> PlayableAudio
}

enum SourceID {
    static let youtube = "youtube"
    static let jiosaavn = "jiosaavn"
    static let soundcloud = "soundcloud"
    static let podcast = "podcast"
}

/// Preferred streaming bitrate, chosen in Settings (Dial's "Audio quality").
enum AudioQuality: String, CaseIterable {
    case low, medium, high

    var targetBitrate: Int {
        switch self {
        case .low:    return 64_000
        case .medium: return 128_000
        case .high:   return 256_000
        }
    }

    /// Display key for the localized label.
    var labelKey: String { rawValue }

    static var current: AudioQuality {
        get { AudioQuality(rawValue: UserDefaults.standard.string(forKey: "xhx.audioQuality") ?? "") ?? .high }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "xhx.audioQuality") }
    }
}

// MARK: - Namespaced ids

extension YTTrack {
    /// Which backend owns this track ("youtube" for bare ids).
    var sourceID: String {
        if let r = id.range(of: ":") {
            let head = String(id[id.startIndex..<r.lowerBound])
            if !head.isEmpty, head.allSatisfy({ $0.isLetter }) { return head }
        }
        return SourceID.youtube
    }

    /// The backend-native id, without the namespace prefix.
    var rawID: String {
        if let r = id.range(of: ":") {
            let head = String(id[id.startIndex..<r.lowerBound])
            if !head.isEmpty, head.allSatisfy({ $0.isLetter }) { return String(id[r.upperBound...]) }
        }
        return id
    }
}

extension YTPlaylist {
    var sourceID: String {
        if let r = id.range(of: ":") {
            let head = String(id[id.startIndex..<r.lowerBound])
            if !head.isEmpty, head.allSatisfy({ $0.isLetter }) { return head }
        }
        return SourceID.youtube
    }
}

// MARK: - Registry

/// Routes search + playback across every registered source.
final class SourceRegistry {
    static let shared = SourceRegistry()

    private(set) var all: [MusicSource] = []
    private var byID: [String: MusicSource] = [:]
    /// Tracks whose audio URL is already known (e.g. podcast episodes).
    private var directURLs: [String: PlayableAudio] = [:]

    private let orderKey = "xhx.sources.order"

    private init() {
        register(InnerTubeSource())
        register(JioSaavnSource())
        register(SoundCloudSource())
        applyStoredOrder()
    }

    func register(_ s: MusicSource) {
        if byID[s.id] == nil { all.append(s) }
        byID[s.id] = s
    }

    /// Move a source within the fallback order (drag-to-reorder in Settings).
    func move(from: IndexSet, to: Int) {
        all.move(fromOffsets: from, toOffset: to)
        UserDefaults.standard.set(all.map { $0.id }, forKey: orderKey)
    }

    private func applyStoredOrder() {
        guard let ids = UserDefaults.standard.array(forKey: orderKey) as? [String], !ids.isEmpty else { return }
        var ordered: [MusicSource] = []
        for id in ids { if let s = byID[id] { ordered.append(s) } }
        for s in all where !ordered.contains(where: { $0.id == s.id }) { ordered.append(s) }
        all = ordered
    }

    func source(_ id: String) -> MusicSource? { byID[id] }

    /// Register a track that can be played straight from a known URL.
    func registerDirect(_ track: YTTrack, audio: PlayableAudio) {
        directURLs[track.id] = audio
    }

    /// Resolve a playable URL: a downloaded copy first, then a known direct URL,
    /// then the owning source.
    func resolveAudio(for track: YTTrack) async throws -> PlayableAudio {
        if let local = DownloadManager.shared.localURL(for: track) {
            return PlayableAudio(url: local, mimeType: DownloadManager.shared.mimeType(for: track) ?? "audio/mp4",
                                 bitrate: 0, approxDuration: track.duration)
        }
        if let direct = directURLs[track.id] { return direct }
        guard let src = byID[track.sourceID] ?? byID[SourceID.youtube] else {
            throw StreamError.noFormats
        }
        return try await src.resolveAudio(rawID: track.rawID)
    }

    /// Search every source; failures are ignored so one dead backend never blocks.
    func searchAll(_ query: String, limitPerSource: Int = 20) async -> [YTTrack] {
        var merged: [YTTrack] = []
        for s in all {
            if let part = try? await s.search(query, limit: limitPerSource) {
                merged.append(contentsOf: part)
            }
        }
        return merged
    }
}

// MARK: - YouTube Music source (wraps InnerTube)

final class InnerTubeSource: MusicSource {
    let id = SourceID.youtube
    let displayName = "YouTube Music"
    let accentHex: UInt32 = 0xFA233B

    func search(_ query: String, limit: Int) async throws -> [YTTrack] {
        try await InnerTube.shared.search(query, limit: limit)
    }

    func resolveAudio(rawID: String) async throws -> PlayableAudio {
        try await InnerTube.shared.resolveAudio(videoId: rawID)
    }
}
