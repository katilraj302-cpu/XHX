import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager

    private struct Item: Identifiable { let id: String; let icon: String }

    private let items: [Item] = [
        Item(id: "Playlists", icon: "square.stack.fill"),
        Item(id: "Songs", icon: "music.note"),
        Item(id: "Downloaded", icon: "arrow.down.circle.fill"),
        Item(id: "Liked", icon: "heart.fill"),
        Item(id: "History", icon: "clock.arrow.circlepath"),
        Item(id: "Stats", icon: "chart.bar.fill"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Library").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                    ForEach(items) { item in
                        NavigationLink(value: item.id) {
                            HStack(spacing: 14) {
                                RoundedRectangle(cornerRadius: 10).fill(AppTheme.surfaceVariant)
                                    .frame(width: 46, height: 46)
                                    .overlay(Image(systemName: item.icon).foregroundStyle(AppTheme.accent))
                                Text(item.id).font(.system(size: 16, weight: .medium))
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
        case "Downloaded": return downloads.downloaded.isEmpty ? "" : "\(downloads.downloaded.count)"
        case "Liked": return history.favorites.isEmpty ? "" : "\(history.favorites.count)"
        case "History": return history.recent.isEmpty ? "" : "\(history.recent.count)"
        case "Songs": return library.homeTracks.isEmpty ? "" : "\(library.homeTracks.count)"
        default: return ""
        }
    }

    @ViewBuilder
    private func destination(_ key: String) -> some View {
        switch key {
        case "Songs":
            TrackListView(title: "Songs", tracks: library.homeTracks, mode: .plain, emptyText: "YouTube Music se songs load ho rahe hain…")
        case "Downloaded":
            TrackListView(title: "Downloaded", tracks: downloads.downloaded, mode: .downloads, emptyText: "Koi download nahi. Now Playing me Save dabao.")
        case "Liked":
            TrackListView(title: "Liked", tracks: history.favorites, mode: .favorites, emptyText: "Koi liked gaana nahi.")
        case "History":
            TrackListView(title: "History", tracks: history.recent, mode: .history, emptyText: "Abhi kuch play nahi kiya.")
        case "Playlists":
            PlaylistsView()
        case "Stats":
            StatsView()
        default:
            Text("—")
        }
    }
}
