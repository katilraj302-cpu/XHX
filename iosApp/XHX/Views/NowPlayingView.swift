import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerModel
    @Binding var isPresented: Bool
    @State private var scrub: Double = 0
    @State private var scrubbing = false

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Button { isPresented = false } label: {
                        Image(systemName: "chevron.down").font(.system(size: 18))
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain)
                    Spacer()
                    Text("NOW PLAYING").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppTheme.onSurfaceVariant)
                    Spacer()
                    Button { player.aiMixEnabled.toggle() } label: {
                        Image(systemName: "waveform.badge.magnifyingglass")
                            .foregroundStyle(player.aiMixEnabled ? AppTheme.accent : AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain)
                }
                .padding(.top, 12)

                artwork

                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Text(player.current?.artist ?? "")
                            .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                            .lineLimit(1)
                        if player.aiMixEnabled {
                            Text(player.mixActive ? "AI MIX" : "AI MIX READY")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(AppTheme.brandGradient, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    Text(player.current?.title ?? "Nothing playing")
                        .font(AppTheme.display(24, weight: .bold))
                        .foregroundStyle(AppTheme.onBackground)
                        .lineLimit(2).multilineTextAlignment(.center)
                }

                slider

                controls

                HStack(spacing: 30) {
                    Label("Lyrics", systemImage: "quote.bubble")
                    Label("Shuffle", systemImage: "shuffle")
                    Label("Up next", systemImage: "list.bullet")
                }
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.onSurfaceVariant)

                if !player.status.isEmpty {
                    Text(player.status).font(.system(size: 11)).foregroundStyle(AppTheme.onSurfaceVariant)
                }

                Spacer()
            }
            .padding(.horizontal, 26)
        }
        .preferredColorScheme(.dark)
        .onAppear { scrub = player.progress }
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

    private func timeString(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "0:00" }
        let s = Int(t)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
