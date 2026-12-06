import SwiftUI

struct StatsView: View {
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var player: PlayerModel

    private var known: [String: YTTrack] {
        var m: [String: YTTrack] = [:]
        for t in history.favorites { m[t.id] = t }
        for t in history.recent { m[t.id] = t }
        return m
    }

    private var top: [(track: YTTrack, count: Int)] {
        let m = known
        return history.playCounts
            .compactMap { (id, c) -> (YTTrack, Int)? in m[id].map { ($0, c) } }
            .sorted { $0.1 > $1.1 }
            .prefix(25)
            .map { (track: $0.0, count: $0.1) }
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        statCard(L.t("stats_plays"), "\(history.playCounts.values.reduce(0, +))")
                        statCard(L.t("songs"), "\(history.playCounts.count)")
                    }
                    HStack(spacing: 12) {
                        statCard(L.t("auto_liked"), "\(history.favorites.count)")
                        statCard(L.t("history"), "\(history.recent.count)")
                    }

                    Text(L.t("library_most_played")).font(AppTheme.display(20, weight: .bold))
                        .foregroundStyle(AppTheme.onBackground).padding(.top, 6)

                    if top.isEmpty {
                        Text(L.t("library_empty"))
                            .font(.system(size: 13)).foregroundStyle(AppTheme.onSurfaceVariant)
                    }

                    ForEach(Array(top.enumerated()), id: \.offset) { idx, row in
                        Button { player.playTrack(row.track, in: top.map { $0.track }) } label: {
                            HStack(spacing: 12) {
                                Text("\(idx + 1)").font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(AppTheme.onSurfaceVariant).frame(width: 22)
                                ArtworkTile(title: row.track.title, url: row.track.thumbnail).frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.track.title).font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                    Text(row.track.artist).font(.system(size: 11))
                                        .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                }
                                Spacer()
                                Text("\(row.count)×").font(.system(size: 13, weight: .bold)).foregroundStyle(AppTheme.accent)
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10).padding(.bottom, 140)
            }
        }
        .navigationTitle(L.t("replay"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func statCard(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(AppTheme.display(26, weight: .heavy)).foregroundStyle(AppTheme.onBackground)
            Text(label).font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 14))
    }
}
