import SwiftUI

struct RootTabView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager
    @EnvironmentObject var library: LibraryStore
    @State private var tab: Int = 0
    @State private var showNowPlaying = false

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.background.ignoresSafeArea()

            Group {
                switch tab {
                case 0: HomeView(onOpenSearch: { tab = 4 },
                                 onSearch: { q in library.search(q); tab = 4 })
                case 1: PlaylistsView()
                case 2: PodcastsView()
                case 3: LibraryView()
                default: SearchView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 0) {
                if player.current != nil {
                    MiniPlayerView(onTap: { showNowPlaying = true })
                }
                TabBar(tab: $tab)
            }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView(isPresented: $showNowPlaying)
                .environmentObject(player)
                .environmentObject(history)
                .environmentObject(downloads)
        }
    }
}

private struct TabBar: View {
    @Binding var tab: Int
    private let items: [(key: String, icon: String)] = [
        ("home", "house.fill"),
        ("playlists", "music.note.list"),
        ("podcasts", "dot.radiowaves.left.and.right"),
        ("library", "books.vertical.fill"),
        ("search", "magnifyingglass")
    ]
    var body: some View {
        HStack {
            ForEach(0..<items.count, id: \.self) { i in
                Button {
                    tab = i
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: items[i].icon).font(.system(size: 19))
                        Text(L.t(items[i].key)).font(.system(size: 10)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(tab == i ? AppTheme.accent : AppTheme.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 24)
        .background(AppTheme.tabBar)
    }
}
