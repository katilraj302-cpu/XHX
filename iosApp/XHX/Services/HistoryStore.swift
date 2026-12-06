import Foundation
import Combine

/// A track flattened for persistence (avoids coupling stored data to YTTrack).
struct StoredTrack: Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let duration: Double
    let thumb: String?

    init(_ t: YTTrack) {
        id = t.id
        title = t.title
        artist = t.artist
        duration = t.duration
        thumb = t.thumbnail?.absoluteString
    }

    var track: YTTrack {
        YTTrack(id: id, title: title, artist: artist, duration: duration,
                thumbnail: thumb.flatMap { URL(string: $0) })
    }
}

/// One playback event, timestamped (feeds the "Your Replay" stats).
struct PlayEvent: Codable, Hashable {
    let id: String
    let date: Date
}

/// Liked songs, play history and play counts — persisted to UserDefaults.
final class HistoryStore: ObservableObject {
    static let shared = HistoryStore()

    @Published private(set) var favorites: [YTTrack] = []
    @Published private(set) var recent: [YTTrack] = []
    @Published private(set) var playCounts: [String: Int] = [:]
    @Published private(set) var events: [PlayEvent] = []

    private let favKey = "xhx.favorites.v1"
    private let recentKey = "xhx.recent.v1"
    private let countKey = "xhx.playcounts.v1"
    private let eventsKey = "xhx.events.v1"
    private let maxRecent = 100
    private let maxEvents = 20000

    private init() { load() }

    func isFavorite(_ t: YTTrack) -> Bool { favorites.contains { $0.id == t.id } }

    // MARK: Derived feeds (Dial's Library rows)

    /// Every track we know about (liked + recently played), de-duplicated.
    var allKnownTracks: [YTTrack] {
        var seen = Set<String>()
        var out: [YTTrack] = []
        for t in favorites + recent where seen.insert(t.id).inserted { out.append(t) }
        return out
    }

    /// Tracks sorted by how often they were played (only played ones).
    var mostPlayed: [YTTrack] {
        allKnownTracks
            .filter { (playCounts[$0.id] ?? 0) > 0 }
            .sorted { (playCounts[$0.id] ?? 0) > (playCounts[$1.id] ?? 0) }
    }

    /// Liked songs you have not played in the last 30 days.
    var forgottenFavorites: [YTTrack] {
        let cutoff = Date().addingTimeInterval(-30 * 24 * 3600)
        let recentIDs = Set(events.filter { $0.date > cutoff }.map(\.id))
        return favorites.filter { !recentIDs.contains($0.id) }
    }

    func toggleFavorite(_ t: YTTrack) {
        if let i = favorites.firstIndex(where: { $0.id == t.id }) {
            favorites.remove(at: i)
        } else {
            favorites.insert(t, at: 0)
        }
        save()
    }

    /// Replace all local data with an imported backup.
    func restore(_ b: Backup) {
        favorites = b.favorites.map(\.track)
        recent = b.recent.map(\.track)
        playCounts = b.playCounts
        events = b.events
        save()
    }

    func recordPlay(_ t: YTTrack) {
        recent.removeAll { $0.id == t.id }
        recent.insert(t, at: 0)
        if recent.count > maxRecent { recent = Array(recent.prefix(maxRecent)) }
        playCounts[t.id, default: 0] += 1
        events.append(PlayEvent(id: t.id, date: Date()))
        if events.count > maxEvents { events = Array(events.suffix(maxEvents)) }
        save()
    }

    // MARK: Persistence

    private func load() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: favKey), let arr = try? JSONDecoder().decode([StoredTrack].self, from: data) {
            favorites = arr.map { $0.track }
        }
        if let data = d.data(forKey: recentKey), let arr = try? JSONDecoder().decode([StoredTrack].self, from: data) {
            recent = arr.map { $0.track }
        }
        if let data = d.data(forKey: countKey), let m = try? JSONDecoder().decode([String: Int].self, from: data) {
            playCounts = m
        }
        if let data = d.data(forKey: eventsKey), let ev = try? JSONDecoder().decode([PlayEvent].self, from: data) {
            events = ev
        }
    }

    private func save() {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(favorites.map(StoredTrack.init)) { d.set(data, forKey: favKey) }
        if let data = try? JSONEncoder().encode(recent.map(StoredTrack.init)) { d.set(data, forKey: recentKey) }
        if let data = try? JSONEncoder().encode(playCounts) { d.set(data, forKey: countKey) }
        if let data = try? JSONEncoder().encode(events) { d.set(data, forKey: eventsKey) }
    }
}
