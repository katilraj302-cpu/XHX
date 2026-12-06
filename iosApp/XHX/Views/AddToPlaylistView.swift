import SwiftUI

/// Sheet shown from a song's context menu — Dial's "Add to playlist".
struct AddToPlaylistView: View {
    let track: YTTrack
    @EnvironmentObject var store: PlaylistStore
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section(L.t("new_playlist")) {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill").foregroundStyle(AppTheme.accent)
                        TextField(L.t("playlist_name"), text: $newName)
                        Button(L.t("create_playlist")) {
                            let p = store.create(newName)
                            store.add(track, to: p.id)
                            dismiss()
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section {
                    ForEach(store.playlists) { p in
                        Button {
                            store.add(track, to: p.id)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.name).foregroundStyle(AppTheme.onBackground)
                                    Text("\(p.tracks.count) \(L.t("songs"))")
                                        .font(.caption).foregroundStyle(AppTheme.onSurfaceVariant)
                                }
                                Spacer()
                                if store.contains(track, in: p.id) {
                                    Image(systemName: "checkmark").foregroundStyle(AppTheme.accent)
                                }
                            }
                        }
                    }
                } header: {
                    if !store.playlists.isEmpty { Text(L.t("add_to_playlist")) }
                }
            }
            .navigationTitle(L.t("add_to_playlist"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("cancel")) { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// A local playlist's songs, reusing the standard track list.
struct LocalPlaylistView: View {
    let playlist: StoredPlaylist
    @EnvironmentObject var store: PlaylistStore

    var body: some View {
        TrackListView(title: playlist.name, tracks: store.tracks(in: playlist.id))
    }
}
