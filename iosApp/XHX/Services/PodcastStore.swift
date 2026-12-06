import Foundation

/// A followed podcast show, persisted (URL isn't Codable, so we store strings).
struct StoredShow: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var artist: String
    var artwork: String?
    var feed: String?

    init(_ s: PodcastShow) {
        id = s.id
        name = s.name
        artist = s.artist
        artwork = s.artwork?.absoluteString
        feed = s.feed
    }

    var show: PodcastShow {
        PodcastShow(id: id, name: name, artist: artist,
                    artwork: artwork.flatMap { URL(string: $0) }, feed: feed)
    }
}

/// The user's followed podcast shows (Dial's Podcasts library).
final class PodcastStore: ObservableObject {
    static let shared = PodcastStore()

    @Published private(set) var shows: [StoredShow] = []
    private let key = "xhx.podcasts.v1"

    init() { load() }

    func isSubscribed(_ s: PodcastShow) -> Bool { shows.contains { $0.id == s.id } }

    func toggle(_ s: PodcastShow) {
        if let i = shows.firstIndex(where: { $0.id == s.id }) {
            shows.remove(at: i)
        } else {
            shows.insert(StoredShow(s), at: 0)
        }
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(shows) { UserDefaults.standard.set(d, forKey: key) }
    }

    private func load() {
        guard let d = UserDefaults.standard.data(forKey: key),
              let v = try? JSONDecoder().decode([StoredShow].self, from: d) else { return }
        shows = v
    }
}
