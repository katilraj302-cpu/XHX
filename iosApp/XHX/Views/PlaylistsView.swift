import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var store: PlaylistStore
    @State private var showSettings = false
    @State private var selected: YTPlaylist?
    @State private var localSelected: StoredPlaylist?
    @State private var showNew = false
    @State private var newName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L.t("playlists")).font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                    Spacer()
                    Button { showNew = true } label: {
                        Image(systemName: "plus").foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain).padding(.top, 8)
                    Button { showSettings = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain).padding(.top, 8)
                }

                // MARK: Your playlists (on device)
                if !store.playlists.isEmpty {
                    Text(L.t("new_playlist")).font(AppTheme.display(18, weight: .bold))
                    ForEach(store.playlists) { p in
                        Button { localSelected = p } label: {
                            HStack(spacing: 14) {
                                ArtworkTile(title: p.name, url: p.tracks.first?.track.thumbnail)
                                    .frame(width: 52, height: 52)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(p.name).font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                    Text("\(p.tracks.count) \(L.t("songs"))")
                                        .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(AppTheme.onSurfaceVariant)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    Text(L.t("library")).font(AppTheme.display(18, weight: .bold)).padding(.top, 6)
                }

                if library.playlists.isEmpty {
                    Text(L.t("library_empty"))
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
        .sheet(item: $localSelected) { p in
            NavigationStack { LocalPlaylistView(playlist: p) }
        }
        .alert(L.t("new_playlist"), isPresented: $showNew) {
            TextField(L.t("playlist_name"), text: $newName)
            Button(L.t("cancel"), role: .cancel) { newName = "" }
            Button(L.t("create_playlist")) {
                store.create(newName)
                newName = ""
            }
        }
    }
}
