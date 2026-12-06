import SwiftUI

enum TrackListMode { case plain, favorites, downloads, history }

/// Wrapper so a plain artist name can drive an item-based sheet (String isn't Identifiable).
struct ArtistRef: Identifiable, Hashable { let name: String; var id: String { name } }

/// Reusable track list used by Favorites / Downloads / History / Songs screens.
struct TrackListView: View {
    let title: String
    let tracks: [YTTrack]
    var mode: TrackListMode = .plain
    var emptyText: String = L.t("library_empty")
    var showsDownloadAll: Bool = false

    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager
    @State private var addTarget: YTTrack?
    @State private var artistTarget: ArtistRef?

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            if tracks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list").font(.system(size: 40)).foregroundStyle(AppTheme.onSurfaceVariant)
                    Text(emptyText).font(.system(size: 14)).foregroundStyle(AppTheme.onSurfaceVariant)
                }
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
                        if showsDownloadAll && !tracks.isEmpty {
                            Button { downloadAll() } label: {
                                Image(systemName: "arrow.down.circle")
                                    .font(.system(size: 20))
                                    .foregroundStyle(AppTheme.accent)
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16).padding(.top, 12)

                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(tracks) { t in
                                row(t)
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10).padding(.bottom, 140)
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $addTarget) { t in AddToPlaylistView(track: t) }
        .sheet(item: $artistTarget) { ref in
            NavigationStack { ArtistView(name: ref.name) }
        }
    }

    private func shareURL(_ t: YTTrack) -> URL {
        if t.sourceID == SourceID.youtube {
            return URL(string: "https://music.youtube.com/watch?v=\(t.rawID)")
                ?? fallbackURL(t)
        }
        return fallbackURL(t)
    }

    private func fallbackURL(_ t: YTTrack) -> URL {
        var c = URLComponents(string: "https://music.youtube.com/search")
        c?.queryItems = [URLQueryItem(name: "q", value: "\(t.title) \(t.artist)")]
        return c?.url ?? URL(string: "https://music.youtube.com")!
    }

    private func downloadAll() {
        for t in tracks where !downloads.isDownloaded(t) {
            downloads.download(t)
        }
    }

    private func row(_ t: YTTrack) -> some View {
        Button {
            player.playTrack(t, in: tracks)
        } label: {
            HStack(spacing: 12) {
                ArtworkTile(title: t.title, url: t.thumbnail).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(player.current?.id == t.id ? AppTheme.accent : AppTheme.onBackground)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(t.artist).font(.system(size: 12))
                            .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                        if t.sourceID != SourceID.youtube {
                            Text(SourceRegistry.shared.source(t.sourceID)?.displayName ?? t.sourceID)
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(AppTheme.surfaceVariant, in: Capsule())
                                .foregroundStyle(AppTheme.onSurfaceVariant)
                        }
                    }
                }
                Spacer()
                trailing(t)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                player.playNext(t)
            } label: { Label(L.t("play_next"), systemImage: "text.line.first.and.arrowtriangle.forward") }

            Button {
                player.addToQueue(t)
            } label: { Label(L.t("add_to_queue"), systemImage: "text.append") }

            Button {
                history.toggleFavorite(t)
            } label: {
                Label(L.t("like"), systemImage: history.isFavorite(t) ? "heart.slash" : "heart")
            }

            Button {
                addTarget = t
            } label: {
                Label(L.t("add_to_playlist"), systemImage: "text.badge.plus")
            }

            Button {
                SpeedDialStore.shared.toggle(t)
            } label: {
                if SpeedDialStore.shared.contains(t) {
                    Label(L.t("remove_from_speed_dial"), systemImage: "pin.slash")
                } else {
                    Label(L.t("add_to_speed_dial"), systemImage: "pin")
                }
            }

            Button {
                player.startRadio(t)
            } label: {
                Label(L.t("start_radio"), systemImage: "dot.radiowaves.left.and.right")
            }

            if !t.artist.isEmpty {
                Button {
                    artistTarget = ArtistRef(name: t.artist)
                } label: {
                    Label(L.t("artist"), systemImage: "person.fill")
                }
            }

            ShareLink(item: shareURL(t)) {
                Label(L.t("share"), systemImage: "square.and.arrow.up")
            }

            Button {
                if downloads.isDownloaded(t) { downloads.remove(t) } else { downloads.download(t) }
            } label: {
                Label(downloads.isDownloaded(t) ? L.t("remove") : L.t("download"),
                      systemImage: downloads.isDownloaded(t) ? "trash" : "arrow.down.circle")
            }
        }
    }

    @ViewBuilder
    private func trailing(_ t: YTTrack) -> some View {
        switch mode {
        case .favorites:
            Button { history.toggleFavorite(t) } label: {
                Image(systemName: history.isFavorite(t) ? "heart.fill" : "heart")
                    .foregroundStyle(history.isFavorite(t) ? AppTheme.accent : AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)
        case .downloads:
            Button { downloads.remove(t) } label: {
                Image(systemName: "trash").foregroundStyle(AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)
        default:
            if history.isFavorite(t) {
                Image(systemName: "heart.fill").foregroundStyle(AppTheme.accent)
            }
        }
    }
}
