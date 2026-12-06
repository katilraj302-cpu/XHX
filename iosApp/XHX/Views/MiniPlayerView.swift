import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject var player: PlayerModel
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 0) {
                // thin progress line
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(AppTheme.surfaceVariant)
                        Rectangle().fill(AppTheme.accent)
                            .frame(width: geo.size.width * progressFraction)
                    }
                }
                .frame(height: 2)

                HStack(spacing: 12) {
                    smallArtwork
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.current?.title ?? "")
                            .font(AppTheme.display(14, weight: .semibold))
                            .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(player.mixActive ? AppTheme.accent : AppTheme.onSurfaceVariant)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 20)).foregroundStyle(AppTheme.onBackground)
                    }.buttonStyle(.plain)
                    Button { player.next() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 18)).foregroundStyle(AppTheme.onBackground)
                    }.buttonStyle(.plain).padding(.leading, 6)
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
            }
            .background(AppTheme.surface)
        }
        .buttonStyle(.plain)
    }

    private var progressFraction: Double {
        guard player.duration > 0 else { return 0 }
        return max(0, min(1, player.progress / player.duration))
    }

    private var subtitle: String {
        if player.mixActive {
            return "\(L.t("mixing")) · \(L.f("mix_view_seconds", Int(player.mixSecondsLeft)))"
        }
        return player.current?.artist ?? ""
    }

    @ViewBuilder private var smallArtwork: some View {
        if let url = player.current?.thumbnail {
            AsyncImage(url: url) { img in
                img.resizable().scaledToFill()
            } placeholder: {
                AppTheme.brandGradient.overlay(Image(systemName: "waveform").foregroundStyle(.white))
            }
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(AppTheme.brandGradient)
                .frame(width: 42, height: 42)
                .overlay(Image(systemName: "waveform").foregroundStyle(.white))
        }
    }
}
