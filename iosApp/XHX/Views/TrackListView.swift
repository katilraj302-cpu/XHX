import SwiftUI

enum TrackListMode { case plain, favorites, downloads, history }

/// Reusable track list used by Favorites / Downloads / History / Songs screens.
struct TrackListView: View {
    let title: String
    let tracks: [YTTrack]
    var mode: TrackListMode = .plain
    var emptyText: String = "Abhi kuch nahi hai."

    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            if tracks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list").font(.system(size: 40)).foregroundStyle(AppTheme.onSurfaceVariant)
                    Text(emptyText).font(.system(size: 14)).foregroundStyle(AppTheme.onSurfaceVariant)
                }
            } else {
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
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ t: YTTrack) -> some View {
        Button {
            player.playTrack(t, in: tracks)
        } label: {
            HStack(spacing: 12) {
                ArtworkTile(title: t.title, url: t.thumbnail).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.onBackground).lineLimit(1)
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
