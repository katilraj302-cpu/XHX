import SwiftUI

struct RootTabView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager
    @State private var tab: Int = 0
    @State private var showNowPlaying = false

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.background.ignoresSafeArea()

            Group {
                switch tab {
                case 0: HomeView()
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
    private let items: [(String, String)] = [
        ("Home", "house.fill"),
        ("Playlists", "music.note.list"),
        ("Podcasts", "dot.radiowaves.left.and.right"),
        ("Search", "magnifyingglass"),
        ("Library", "books.vertical.fill")
    ]
    var body: some View {
        HStack {
            ForEach(0..<items.count, id: \.self) { i in
                Button {
                    tab = i
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: items[i].1).font(.system(size: 19))
                        Text(items[i].0).font(.system(size: 10))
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
