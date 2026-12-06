import SwiftUI

/// Dial's "speed dial": a persisted, ordered list of pinned tracks shown as
/// quick artwork tiles at the top of Home. Pins are stored as `StoredTrack`
/// so titles, artwork and ids survive relaunch.
final class SpeedDialStore: ObservableObject {
    static let shared = SpeedDialStore()

    @Published private(set) var pins: [YTTrack] = []
    @Published private(set) var playlistPins: [YTPlaylist] = []
    @Published private(set) var artistPins: [ArtistPin] = []
    private let key = "xhx.speeddial.pins"
    private let playlistKey = "xhx.speeddial.playlists"
    private let artistKey = "xhx.speeddial.artists"
    private let maxPins = 20

    private init() { load() }

    func contains(_ t: YTTrack) -> Bool { pins.contains { $0.id == t.id } }

    func add(_ t: YTTrack) {
        guard !contains(t) else { return }
        pins.append(t)
        if pins.count > maxPins { pins = Array(pins.prefix(maxPins)) }
        save()
    }

    func remove(_ t: YTTrack) {
        pins.removeAll { $0.id == t.id }
        save()
    }

    func toggle(_ t: YTTrack) { contains(t) ? remove(t) : add(t) }

    func move(from: IndexSet, to: Int) {
        pins.move(fromOffsets: from, toOffset: to)
        save()
    }

    // MARK: Playlist pins

    func containsPlaylist(_ p: YTPlaylist) -> Bool { playlistPins.contains { $0.id == p.id } }

    func addPlaylist(_ p: YTPlaylist) {
        guard !containsPlaylist(p) else { return }
        playlistPins.append(p)
        if playlistPins.count > maxPins { playlistPins = Array(playlistPins.prefix(maxPins)) }
        savePlaylists()
    }

    func removePlaylist(_ p: YTPlaylist) {
        playlistPins.removeAll { $0.id == p.id }
        savePlaylists()
    }

    func togglePlaylist(_ p: YTPlaylist) { containsPlaylist(p) ? removePlaylist(p) : addPlaylist(p) }

    // MARK: Artist pins

    func containsArtist(_ a: ArtistPin) -> Bool { artistPins.contains { $0.id == a.id } }

    func addArtist(_ a: ArtistPin) {
        guard !containsArtist(a) else { return }
        artistPins.append(a)
        if artistPins.count > maxPins { artistPins = Array(artistPins.prefix(maxPins)) }
        saveArtists()
    }

    func removeArtist(_ a: ArtistPin) {
        artistPins.removeAll { $0.id == a.id }
        saveArtists()
    }

    func toggleArtist(_ a: ArtistPin) { containsArtist(a) ? removeArtist(a) : addArtist(a) }

    func clear() {
        pins = []; playlistPins = []; artistPins = []
        save(); savePlaylists(); saveArtists()
    }

    var isEmpty: Bool { pins.isEmpty && playlistPins.isEmpty && artistPins.isEmpty }

    // MARK: Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(pins.map(StoredTrack.init)) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func savePlaylists() {
        if let data = try? JSONEncoder().encode(playlistPins.map(SpeedDialPlaylist.init)) {
            UserDefaults.standard.set(data, forKey: playlistKey)
        }
    }

    private func saveArtists() {
        if let data = try? JSONEncoder().encode(artistPins) {
            UserDefaults.standard.set(data, forKey: artistKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: key),
           let stored = try? JSONDecoder().decode([StoredTrack].self, from: data) {
            pins = stored.map(\.track)
        }
        if let data = UserDefaults.standard.data(forKey: playlistKey),
           let stored = try? JSONDecoder().decode([SpeedDialPlaylist].self, from: data) {
            playlistPins = stored.map(\.playlist)
        }
        if let data = UserDefaults.standard.data(forKey: artistKey),
           let stored = try? JSONDecoder().decode([ArtistPin].self, from: data) {
            artistPins = stored
        }
    }
}

/// A pinned artist (name + optional artwork), shown in the Home speed dial.
struct ArtistPin: Identifiable, Hashable, Codable {
    var id: String { name }
    let name: String
    let thumb: String?

    init(name: String, thumb: String? = nil) {
        self.name = name
        self.thumb = thumb
    }

    var thumbURL: URL? { thumb.flatMap { URL(string: $0) } }
}

/// Codable snapshot of a playlist *pinned to the speed dial* (distinct from the
/// local-playlist `StoredPlaylist` in PlaylistStore).
struct SpeedDialPlaylist: Codable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let thumb: String?
    let trackCount: Int

    init(_ p: YTPlaylist) {
        id = p.id
        title = p.title
        subtitle = p.subtitle
        thumb = p.thumbnail?.absoluteString
        trackCount = p.trackCount
    }

    var playlist: YTPlaylist {
        YTPlaylist(id: id, title: title, subtitle: subtitle,
                   thumbnail: thumb.flatMap { URL(string: $0) }, trackCount: trackCount)
    }
}
