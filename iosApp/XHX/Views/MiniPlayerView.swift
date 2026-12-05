import SwiftUI

struct MiniPlayerView: View {
    var onTap: () -> Void
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.brandGradient)
                    .frame(width: 42, height: 42)
                    .overlay(
                        Image(systemName: "waveform")
                            .foregroundStyle(.white)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chitta Kurta").font(AppTheme.display(14, weight: .semibold))
                    Text("Jordan Sandhu, Gur Sidhu").font(.system(size: 12))
                        .foregroundStyle(AppTheme.onSurfaceVariant)
                }
                Spacer()
                Image(systemName: "play.fill").font(.system(size: 20))
                Image(systemName: "forward.fill").font(.system(size: 18)).padding(.leading, 6)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .foregroundStyle(AppTheme.onBackground)
            .background(AppTheme.surface)
        }
        .buttonStyle(.plain)
    }
}
