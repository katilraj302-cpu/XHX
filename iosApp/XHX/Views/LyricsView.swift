import SwiftUI

struct LyricsView: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss

    @State private var lyrics: Lyrics?
    @State private var loading = true

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                content
            }
            .navigationTitle(player.current?.title ?? L.t("open_lyrics"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if loading {
            ProgressView().tint(AppTheme.accent)
        } else if let l = lyrics, l.isSynced {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(l.lines.enumerated()), id: \.element.id) { idx, line in
                            Text(line.text.isEmpty ? "♪" : line.text)
                                .font(.system(size: idx == activeIndex(in: l) ? 20 : 16,
                                              weight: idx == activeIndex(in: l) ? .bold : .regular))
                                .foregroundStyle(idx == activeIndex(in: l) ? AppTheme.accent : AppTheme.onBackground.opacity(0.75))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(idx)
                        }
                    }
                    .padding(20)
                }
                .onChange(of: activeIndex(in: l)) { idx in
                    withAnimation { proxy.scrollTo(idx, anchor: .center) }
                }
            }
        } else if let l = lyrics, let plain = l.plain, !plain.isEmpty {
            ScrollView {
                Text(plain)
                    .font(.system(size: 17))
                    .foregroundStyle(AppTheme.onBackground)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
        } else {
            VStack(spacing: 10) {
                Image(systemName: "quote.bubble").font(.system(size: 40)).foregroundStyle(AppTheme.onSurfaceVariant)
                Text(L.t("no_lyrics_for_track")).font(.system(size: 14)).foregroundStyle(AppTheme.onSurfaceVariant)
            }
        }
    }

    private func activeIndex(in l: Lyrics) -> Int {
        let lines = l.lines
        guard !lines.isEmpty else { return -1 }
        return lines.lastIndex(where: { $0.time <= player.progress }) ?? -1
    }

    private func load() async {
        guard let t = player.current else { loading = false; return }
        let dur = player.duration > 0 ? player.duration : t.duration
        lyrics = await LyricsService.shared.fetch(title: t.title, artist: t.artist, duration: dur)
        loading = false
    }
}
