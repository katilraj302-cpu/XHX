import Foundation

/// A user-made playlist (name + songs) — persisted to UserDefaults, mirroring
/// Dial's on-device playlists. Distinct from YouTube Music playlists.
struct StoredPlaylist: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var tracks: [StoredTrack]

    /// A YouTube Music playlist id returned by `create()` looks like "VL…"; our
    /// local ones are plain UUIDs so the two never collide.
    var asPlaylist: YTPlaylist {
        YTPlaylist(id: id, title: name, subtitle: "\(tracks.count)", thumbnail: tracks.first?.track.thumbnail,
                   trackCount: tracks.count)
    }
}

/// Create / rename / delete local playlists and add or remove songs.
final class PlaylistStore: ObservableObject {
    static let shared = PlaylistStore()

    @Published private(set) var playlists: [StoredPlaylist] = []

    private let key = "xhx.playlists.v1"

    init() { load() }

    // MARK: Queries

    func stored(_ id: String) -> StoredPlaylist? {
        playlists.first { $0.id == id }
    }

    func tracks(in id: String) -> [YTTrack] {
        stored(id)?.tracks.map(\.track) ?? []
    }

    func contains(_ track: YTTrack, in id: String) -> Bool {
        stored(id)?.tracks.contains { $0.id == track.id } ?? false
    }

    // MARK: Mutations

    @discardableResult
    func create(_ name: String) -> StoredPlaylist {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = StoredPlaylist(id: UUID().uuidString,
                               name: trimmed.isEmpty ? "Playlist" : trimmed,
                               tracks: [])
        playlists.append(p)
        save()
        return p
    }

    func rename(_ id: String, to name: String) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists[i].name = trimmed
        save()
    }

    func delete(_ id: String) {
        playlists.removeAll { $0.id == id }
        save()
    }

    /// Returns true when the song was actually added (false if already there).
    @discardableResult
    func add(_ track: YTTrack, to id: String) -> Bool {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return false }
        guard !playlists[i].tracks.contains(where: { $0.id == track.id }) else { return false }
        playlists[i].tracks.append(StoredTrack(track))
        save()
        return true
    }

    func remove(_ track: YTTrack, from id: String) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[i].tracks.removeAll { $0.id == track.id }
        save()
    }

    func reorder(_ id: String, from offsets: IndexSet, to destination: Int) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[i].tracks.move(fromOffsets: offsets, toOffset: destination)
        save()
    }

    // MARK: Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(playlists) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([StoredPlaylist].self, from: data) else { return }
        playlists = decoded
    }
}
