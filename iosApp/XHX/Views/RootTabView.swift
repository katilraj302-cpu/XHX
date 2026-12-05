import SwiftUI

struct RootTabView: View {
    @State private var tab: Int = 0
    @State private var showNowPlaying = false

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.background.ignoresSafeArea()

            TabView(selection: $tab) {
                HomeView().tag(0)
                PlaylistsView().tag(1)
                PodcastsView().tag(2)
                LibraryView().tag(3)
            }
            .tabViewStyle(.automatic)

            VStack(spacing: 0) {
                MiniPlayerView(onTap: { showNowPlaying = true })
                TabBar(tab: $tab)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingView()
        }
    }
}

private struct TabBar: View {
    @Binding var tab: Int
    private let items: [(String, String)] = [
        ("Home", "house.fill"),
        ("Playlists", "music.note.list"),
        ("Podcasts", "dot.radiowaves.left.and.right"),
        ("Library", "books.vertical.fill")
    ]
    var body: some View {
        HStack {
            ForEach(0..<items.count, id: \.self) { i in
                Button {
                    tab = i
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: items[i].1).font(.system(size: 20))
                        Text(items[i].0).font(.system(size: 11))
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(tab == i ? AppTheme.accent : AppTheme.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 26)
        .background(.ultraThinMaterial)
    }
}
