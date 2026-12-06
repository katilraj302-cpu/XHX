import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var downloads: DownloadManager
    @Binding var isPresented: Bool
    @State private var scrub: Double = 0
    @State private var scrubbing = false
    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var showSleepTimer = false

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            // Blurred artwork backdrop, like Dial's now-playing screen.
            if let url = player.current?.thumbnail {
                AsyncImage(url: url) { img in
                    img.resizable().scaledToFill()
                } placeholder: { Color.clear }
                .ignoresSafeArea()
                .blur(radius: 60, opaque: true)
                .opacity(0.35)
                .overlay(AppTheme.background.opacity(0.45))
                .ignoresSafeArea()
            }

            VStack(spacing: 18) {
                topBar
                artwork

                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Text(player.current?.artist ?? "")
                            .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                            .lineLimit(1)
                        if player.aiMixEnabled {
                            Text(player.mixActive ? L.t("mixing") : L.t("ai_mix"))
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(AppTheme.brandGradient, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    Text(player.current?.title ?? L.t("listen_together_nothing_playing"))
                        .font(AppTheme.display(24, weight: .bold))
                        .foregroundStyle(AppTheme.onBackground)
                        .lineLimit(2).multilineTextAlignment(.center)
                }

                slider
                controls
                actionRow

                if !player.status.isEmpty {
                    Text(player.status).font(.system(size: 11)).foregroundStyle(AppTheme.onSurfaceVariant)
                }
                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .preferredColorScheme(.dark)
        .onAppear { scrub = player.progress }
        .sheet(isPresented: $showLyrics) { LyricsView().environmentObject(player) }
        .sheet(isPresented: $showQueue) { QueueView().environmentObject(player) }
        .sheet(isPresented: $showSleepTimer) { SleepTimerView().environmentObject(player) }
    }

    private var topBar: some View {
        HStack {
            Button { isPresented = false } label: {
                Image(systemName: "chevron.down").font(.system(size: 18))
                    .foregroundStyle(AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)
            Spacer()
            Text(L.t("now_playing")).font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppTheme.onSurfaceVariant)
            Spacer()
            Button { if let c = player.current { player.startRadio(c) } } label: {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .foregroundStyle(AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)
            Button { showSleepTimer = true } label: {
                Image(systemName: player.sleepTimerEndsAt != nil ? "moon.zzz.fill" : "moon.zzz")
                    .foregroundStyle(player.sleepTimerEndsAt != nil ? AppTheme.accent : AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)
            Button { player.aiMixEnabled.toggle() } label: {
                Image(systemName: "waveform.badge.magnifyingglass")
                    .foregroundStyle(player.aiMixEnabled ? AppTheme.accent : AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)
        }
        .padding(.top, 12)
        .contentShape(Rectangle())
        .gesture(
            DragGesture().onEnded { v in
                if v.translation.height > 60 { isPresented = false }
            }
        )
    }

    private var artwork: some View {
        Group {
            if let url = player.current?.thumbnail {
                AsyncImage(url: url) { img in
                    img.resizable().scaledToFill()
                } placeholder: {
                    RoundedRectangle(cornerRadius: 18).fill(AppTheme.brandGradient)
                        .overlay(Image(systemName: "music.note").font(.system(size: 70)).foregroundStyle(.white))
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 18))
            } else {
                RoundedRectangle(cornerRadius: 18)
                    .fill(AppTheme.brandGradient)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(Image(systemName: "music.note").font(.system(size: 70)).foregroundStyle(.white))
            }
        }
        .shadow(color: .black.opacity(0.5), radius: 24, y: 12)
    }

    private var slider: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppTheme.surfaceVariant)
                    Capsule().fill(AppTheme.accent)
                        .frame(width: geo.size.width * fraction)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            scrubbing = true
                            scrub = max(0, min(1, v.location.x / geo.size.width)) * max(1, player.duration)
                        }
                        .onEnded { _ in
                            scrubbing = false
                            player.seek(to: scrub)
                        }
                )
            }
            .frame(height: 5)

            HStack {
                Text(timeString(scrubbing ? scrub : player.progress))
                Spacer()
                Text("-" + timeString(max(0, player.duration - (scrubbing ? scrub : player.progress))))
            }
            .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
        }
    }

    private var fraction: Double {
        guard player.duration > 0 else { return 0 }
        let p = scrubbing ? scrub : player.progress
        return max(0, min(1, p / player.duration))
    }

    private var controls: some View {
        HStack(spacing: 40) {
            Button { player.previous() } label: { Image(systemName: "backward.fill").font(.system(size: 28)) }
            Button { player.togglePlay() } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 62)).foregroundStyle(AppTheme.accent)
            }
            Button { player.next() } label: { Image(systemName: "forward.fill").font(.system(size: 28)) }
        }
        .foregroundStyle(AppTheme.onBackground)
        .buttonStyle(.plain)
    }

    private var actionRow: some View {
        HStack(spacing: 26) {
            Button { if let c = player.current { history.toggleFavorite(c) } } label: {
                VStack(spacing: 4) {
                    Image(systemName: favIcon).font(.system(size: 18))
                        .foregroundStyle(isFav ? AppTheme.accent : AppTheme.onSurfaceVariant)
                    Text(L.t("like")).font(.system(size: 10)).foregroundStyle(AppTheme.onSurfaceVariant)
                }
            }.buttonStyle(.plain)

            Button { showLyrics = true } label: {
                VStack(spacing: 4) {
                    Image(systemName: "quote.bubble").font(.system(size: 18))
                    Text(L.t("open_lyrics")).font(.system(size: 10))
                }.foregroundStyle(AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)

            Button { player.shuffleEnabled.toggle() } label: {
                VStack(spacing: 4) {
                    Image(systemName: "shuffle").font(.system(size: 18))
                    Text(L.t("shuffle")).font(.system(size: 10))
                }.foregroundStyle(player.shuffleEnabled ? AppTheme.accent : AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)

            Button { showQueue = true } label: {
                VStack(spacing: 4) {
                    Image(systemName: "list.bullet").font(.system(size: 18))
                    Text(L.t("up_next")).font(.system(size: 10))
                }.foregroundStyle(AppTheme.onSurfaceVariant)
            }.buttonStyle(.plain)

            Button { if let c = player.current { download(c) } } label: {
                VStack(spacing: 4) {
                    Image(systemName: downloadIcon).font(.system(size: 18))
                        .foregroundStyle(isDownloaded ? AppTheme.accent : AppTheme.onSurfaceVariant)
                    Text(isDownloaded ? L.t("saved") : L.t("save")).font(.system(size: 10)).foregroundStyle(AppTheme.onSurfaceVariant)
                }
            }.buttonStyle(.plain)
        }
    }

    private var isFav: Bool { player.current.map { history.isFavorite($0) } ?? false }
    private var favIcon: String { isFav ? "heart.fill" : "heart" }
    private var isDownloaded: Bool { player.current.map { downloads.isDownloaded($0) } ?? false }
    private var isDownloading: Bool { player.current.map { downloads.downloading.contains($0.id) } ?? false }
    private var downloadIcon: String { isDownloaded ? "arrow.down.circle.fill" : (isDownloading ? "arrow.down.circle" : "arrow.down.circle") }

    private func download(_ t: YTTrack) {
        if downloads.isDownloaded(t) { downloads.remove(t) } else { downloads.download(t) }
    }

    private func timeString(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "0:00" }
        let s = Int(t)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
