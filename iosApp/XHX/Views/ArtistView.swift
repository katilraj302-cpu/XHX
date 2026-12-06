import SwiftUI

/// A lightweight artist page: the artist's songs, loaded by searching the name.
struct ArtistView: View {
    let name: String
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var tracks: [YTTrack] = []
    @State private var loading = true
    @ObservedObject private var speedDial = SpeedDialStore.shared

    private var pin: ArtistPin { ArtistPin(name: name, thumb: tracks.first?.thumbnail?.absoluteString) }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            if loading {
                ProgressView().tint(AppTheme.accent)
            } else if tracks.isEmpty {
                Text(L.t("no_results")).font(.system(size: 14))
                    .foregroundStyle(AppTheme.onSurfaceVariant)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 12) {
                        Button { player.playTrack(tracks[0], in: tracks) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "play.fill"); Text(L.t("play"))
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 18).padding(.vertical, 9)
                            .background(AppTheme.brandGradient, in: Capsule())
                            .foregroundStyle(.white)
                        }.buttonStyle(.plain)

                        Button {
                            player.shuffleEnabled = true
                            player.playTrack(tracks.randomElement() ?? tracks[0], in: tracks)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "shuffle"); Text(L.t("shuffle"))
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 18).padding(.vertical, 9)
                            .background(AppTheme.surfaceVariant, in: Capsule())
                            .foregroundStyle(AppTheme.onBackground)
                        }.buttonStyle(.plain)
                        Spacer()
                    }
                    .padding(.horizontal, 16).padding(.top, 12)

                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(tracks) { t in
                                Button { player.playTrack(t, in: tracks) } label: {
                                    HStack(spacing: 12) {
                                        ArtworkTile(title: t.title, url: t.thumbnail).frame(width: 48, height: 48)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(t.title).font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(player.current?.id == t.id ? AppTheme.accent : AppTheme.onBackground)
                                                .lineLimit(1)
                                            Text(t.artist).font(.system(size: 12))
                                                .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                        }
                                        Spacer()
                                    }
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10).padding(.bottom, 140)
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            ToolbarItem(placement: .primaryAction) {
                Button { speedDial.toggleArtist(pin) } label: {
                    Image(systemName: speedDial.containsArtist(pin) ? "pin.fill" : "pin")
                }
                .accessibilityLabel(L.t(speedDial.containsArtist(pin)
                                         ? "remove_from_speed_dial" : "pin_artist_to_speed_dial"))
            }
        }
        .task {
            tracks = (try? await InnerTube.shared.search(name)) ?? []
            loading = false
        }
    }
}
