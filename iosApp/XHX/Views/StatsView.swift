import SwiftUI

struct StatsView: View {
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var player: PlayerModel

    private var cal: Calendar { Calendar.current }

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

    private var totalPlays: Int { history.playCounts.values.reduce(0, +) }

    private var dayCounts: [Date: Int] {
        var m: [Date: Int] = [:]
        for e in history.events { m[cal.startOfDay(for: e.date), default: 0] += 1 }
        return m
    }

    private var daysListened: Int { dayCounts.count }

    private var dailyAverage: Double {
        guard daysListened > 0 else { return 0 }
        return Double(totalPlays) / Double(daysListened)
    }

    private var biggestDay: (date: Date, count: Int)? {
        dayCounts.max { $0.value < $1.value }.map { ($0.key, $0.value) }
    }

    private var listeningSince: Date? { history.events.map(\.date).min() }

    private var hourBuckets: [Int] {
        var b = [Int](repeating: 0, count: 24)
        for e in history.events { b[cal.component(.hour, from: e.date)] += 1 }
        return b
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        statCard(L.t("stats_plays"), "\(totalPlays)", L.t("songs") + " " + "\(history.playCounts.count)")
                        statCard(L.t("stats_days_listened"), "\(daysListened)", L.t("stats_daily_average_detail"))
                        statCard(L.t("stats_daily_average"), String(format: "%.1f", dailyAverage), L.t("stats_daily_average_detail"))
                        statCard(L.t("stats_biggest_day"),
                                 biggestDay.map { "\($0.count)" } ?? "0",
                                 biggestDay.map { Self.dateString($0.date) } ?? "—")
                    }

                    if let since = listeningSince {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar").foregroundStyle(AppTheme.accent)
                            Text("\(L.t("stats_listening_since")) \(Self.dateString(since))")
                                .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                        }
                    }

                    if totalPlays > 0 {
                        Text(L.t("stats_by_hour")).font(AppTheme.display(20, weight: .bold))
                            .foregroundStyle(AppTheme.onBackground).padding(.top, 6)
                        hourChart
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

    private var hourChart: some View {
        let buckets = hourBuckets
        let peak = max(1, buckets.max() ?? 1)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<24, id: \.self) { h in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(h >= 20 || h < 5 ? AppTheme.accent : AppTheme.surfaceVariant)
                        .frame(height: 6 + CGFloat(buckets[h]) / CGFloat(peak) * 54)
                }
            }
            .frame(height: 62, alignment: .bottom)
            HStack {
                Text("0"); Spacer(); Text("6"); Spacer(); Text("12"); Spacer(); Text("18")
            }
            .font(.system(size: 9)).foregroundStyle(AppTheme.onSurfaceVariant)
        }
        .padding(12)
        .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 14))
    }

    private func statCard(_ label: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(AppTheme.display(26, weight: .heavy)).foregroundStyle(AppTheme.onBackground)
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundStyle(AppTheme.onBackground)
            Text(detail).font(.system(size: 10)).foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 14))
    }

    private static func dateString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: d)
    }
}
