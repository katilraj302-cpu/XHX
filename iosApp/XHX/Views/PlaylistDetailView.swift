import SwiftUI

struct PlaylistDetailView: View {
    let playlist: YTPlaylist
    @State private var tracks: [YTTrack] = []
    @State private var loading = true
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var speedDial = SpeedDialStore.shared

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ZStack { AppTheme.background.ignoresSafeArea(); ProgressView().tint(AppTheme.accent) }
                } else {
                    TrackListView(title: playlist.title, tracks: tracks, mode: .plain,
                                  emptyText: L.t("no_results"), showsDownloadAll: true)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("close")) { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        speedDial.togglePlaylist(playlist)
                    } label: {
                        Image(systemName: speedDial.containsPlaylist(playlist) ? "pin.fill" : "pin")
                    }
                    .accessibilityLabel(L.t(speedDial.containsPlaylist(playlist)
                                             ? "remove_from_speed_dial" : "add_to_speed_dial"))
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            do { tracks = try await InnerTube.shared.playlistTracks(browseId: playlist.id) }
            catch { tracks = [] }
            loading = false
        }
    }
}
