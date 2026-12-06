import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager

    private struct Item: Identifiable { let id: String; let icon: String }

    private let items: [Item] = [
        Item(id: "playlists", icon: "square.stack.fill"),
        Item(id: "songs", icon: "music.note"),
        Item(id: "downloaded", icon: "arrow.down.circle.fill"),
        Item(id: "auto_liked", icon: "heart.fill"),
        Item(id: "library_recently_added", icon: "plus.circle.fill"),
        Item(id: "library_recently_played", icon: "play.circle.fill"),
        Item(id: "library_most_played", icon: "chart.line.uptrend.xyaxis"),
        Item(id: "shelf_forgotten_favorites", icon: "clock.arrow.circlepath"),
        Item(id: "history", icon: "clock.fill"),
        Item(id: "your_replay", icon: "chart.bar.fill"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L.t("library")).font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                    ForEach(items) { item in
                        NavigationLink(value: item.id) {
                            HStack(spacing: 14) {
                                RoundedRectangle(cornerRadius: 10).fill(AppTheme.surfaceVariant)
                                    .frame(width: 46, height: 46)
                                    .overlay(Image(systemName: item.icon).foregroundStyle(AppTheme.accent))
                                Text(L.t(item.id)).font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(AppTheme.onBackground)
                                Spacer()
                                Text(badge(for: item.id)).font(.system(size: 13))
                                    .foregroundStyle(AppTheme.onSurfaceVariant)
                                Image(systemName: "chevron.right").foregroundStyle(AppTheme.onSurfaceVariant)
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 160)
            }
            .background(AppTheme.background)
            .navigationDestination(for: String.self) { key in
                destination(key)
            }
        }
    }

    private func badge(for key: String) -> String {
        switch key {
        case "downloaded": return downloads.downloaded.isEmpty ? "" : "\(downloads.downloaded.count)"
        case "auto_liked": return history.favorites.isEmpty ? "" : "\(history.favorites.count)"
        case "history": return history.recent.isEmpty ? "" : "\(history.recent.count)"
        case "library_recently_added": return history.favorites.isEmpty ? "" : "\(history.favorites.count)"
        case "library_recently_played": return history.recent.isEmpty ? "" : "\(history.recent.count)"
        case "library_most_played": return history.mostPlayed.isEmpty ? "" : "\(history.mostPlayed.count)"
        case "shelf_forgotten_favorites": return history.forgottenFavorites.isEmpty ? "" : "\(history.forgottenFavorites.count)"
        case "songs": return library.homeTracks.isEmpty ? "" : "\(library.homeTracks.count)"
        default: return ""
        }
    }

    @ViewBuilder
    private func destination(_ key: String) -> some View {
        switch key {
        case "songs":
            TrackListView(title: L.t("songs"), tracks: library.homeTracks, mode: .plain,
                          emptyText: L.t("loading_your_library"))
        case "downloaded":
            TrackListView(title: L.t("downloaded"), tracks: downloads.downloaded, mode: .downloads,
                          emptyText: L.t("nothing_downloading"))
        case "auto_liked":
            TrackListView(title: L.t("auto_liked"), tracks: history.favorites, mode: .favorites,
                          emptyText: L.t("auto_empty_liked_subtitle"))
        case "history":
            TrackListView(title: L.t("history"), tracks: history.recent, mode: .history,
                          emptyText: L.t("history_empty"))
        case "library_recently_added":
            TrackListView(title: L.t("library_recently_added"), tracks: history.favorites, mode: .favorites,
                          emptyText: L.t("auto_empty_liked_subtitle"))
        case "library_recently_played":
            TrackListView(title: L.t("library_recently_played"), tracks: history.recent, mode: .history,
                          emptyText: L.t("history_empty"))
        case "library_most_played":
            TrackListView(title: L.t("library_most_played"), tracks: history.mostPlayed, mode: .history,
                          emptyText: L.t("history_empty"))
        case "shelf_forgotten_favorites":
            TrackListView(title: L.t("shelf_forgotten_favorites"), tracks: history.forgottenFavorites, mode: .favorites,
                          emptyText: L.t("auto_empty_liked_subtitle"))
        case "playlists":
            PlaylistsView()
        case "your_replay":
            StatsView()
        default:
            Text("—")
        }
    }
}
