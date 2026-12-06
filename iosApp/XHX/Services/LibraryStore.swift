import Foundation
import Combine

/// Feeds the UI. Tries YouTube Music first (home shelves + search) and falls back
/// to bundled sample content so the app is always demonstrable offline.
@MainActor
final class LibraryStore: ObservableObject {

    @Published var homeTracks: [YTTrack] = []
    @Published var homeShelves: [HomeShelf] = []
    @Published var playlists: [YTPlaylist] = []
    @Published var searchResults: [YTTrack] = []
    @Published var loading = false
    @Published var errorText: String?
    @Published var recentSearches: [String] =
        UserDefaults.standard.stringArray(forKey: "recentSearches") ?? []

    private var didLoad = false

    static let sample: [YTTrack] = [
        YTTrack(id: "sample-1", title: "Dont Worry (feat. Gurlez Akhtar)", artist: "Banda Bamb", duration: 199, thumbnail: nil),
        YTTrack(id: "sample-2", title: "Chitta Kurta (feat. Gurlez Akhtar)", artist: "Jordan Sandhu", duration: 181, thumbnail: nil),
        YTTrack(id: "sample-3", title: "I'ma Do My Thiiing", artist: "Sidhu Moose Wala", duration: 173, thumbnail: nil),
        YTTrack(id: "sample-4", title: "Top Fella", artist: "Banda Bamb", duration: 168, thumbnail: nil),
        YTTrack(id: "sample-5", title: "We done", artist: "Darsh Khaira", duration: 179, thumbnail: nil),
        YTTrack(id: "sample-6", title: "Diwali Pataka Hits", artist: "Various", duration: 210, thumbnail: nil),
    ]

    func loadHomeIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        homeTracks = Self.sample
        loading = true
        Task {
            do {
                let shelves = try await InnerTube.shared.homeFeed()
                if !shelves.isEmpty {
                    homeShelves = shelves
                    let tracks = shelves.flatMap { $0.tracks }
                    if !tracks.isEmpty { homeTracks = tracks }
                    playlists = shelves.flatMap { $0.playlists }
                } else {
                    let (pls, tracks) = try await InnerTube.shared.homeShelves()
                    if !tracks.isEmpty { homeTracks = tracks }
                    playlists = pls
                }
                errorText = nil
            } catch {
                errorText = L.t("no_internet_connection")
            }
            loading = false
        }
    }

    func search(_ q: String) {
        let query = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { searchResults = []; return }
        rememberSearch(query)
        loading = true
        Task {
            let merged = await SourceRegistry.shared.searchAll(query, limitPerSource: 20)
            searchResults = merged
            errorText = merged.isEmpty ? L.t("no_results") : nil
            loading = false
        }
    }

    func rememberSearch(_ q: String) {
        let v = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard v.count >= 2 else { return }
        var list = recentSearches.filter { $0.caseInsensitiveCompare(v) != .orderedSame }
        list.insert(v, at: 0)
        if list.count > 12 { list = Array(list.prefix(12)) }
        recentSearches = list
        UserDefaults.standard.set(list, forKey: "recentSearches")
    }

    func clearRecentSearches() {
        recentSearches = []
        UserDefaults.standard.removeObject(forKey: "recentSearches")
    }

    func queueForPlaylist(_ p: YTPlaylist) -> [YTTrack] {
        homeTracks
    }
}
