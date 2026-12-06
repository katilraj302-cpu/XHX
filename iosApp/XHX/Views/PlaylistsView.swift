import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @State private var showSettings = false
    @State private var selected: YTPlaylist?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Playlists").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                    Spacer()
                    Button { showSettings = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain).padding(.top, 8)
                }

                if library.playlists.isEmpty {
                    Text("Playlists from YouTube Music appear here.")
                        .font(.system(size: 13)).foregroundStyle(AppTheme.onSurfaceVariant)
                }

                ForEach(library.playlists) { p in
                    Button { selected = p } label: {
                        HStack(spacing: 14) {
                            ArtworkTile(title: p.title, url: p.thumbnail)
                                .frame(width: 52, height: 52)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.title).font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                if !p.subtitle.isEmpty {
                                    Text(p.subtitle).font(.system(size: 12))
                                        .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(AppTheme.onSurfaceVariant)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 160)
        }
        .background(AppTheme.background)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(item: $selected) { p in
            PlaylistDetailView(playlist: p)
        }
    }
}
