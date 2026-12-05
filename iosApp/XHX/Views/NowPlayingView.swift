import SwiftUI

struct NowPlayingView: View {
    @State private var mixActive = false
    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            VStack(spacing: 22) {
                Capsule().fill(AppTheme.onSurfaceVariant.opacity(0.4))
                    .frame(width: 40, height: 5).padding(.top, 10)

                RoundedRectangle(cornerRadius: 18)
                    .fill(AppTheme.brandGradient)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(Image(systemName: "music.note").font(.system(size: 70)).foregroundStyle(.white))
                    .padding(.horizontal, 26)

                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Text("Darsh Khaira, Manraj Singh Bhangu")
                            .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                        if mixActive {
                            Text("AI MIX").font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(AppTheme.brandGradient, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    Text("We done").font(AppTheme.display(24, weight: .bold))
                }

                // progress
                VStack(spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(AppTheme.surfaceVariant)
                            Capsule().fill(AppTheme.accent).frame(width: geo.size.width * 0.62)
                        }
                    }.frame(height: 5)
                    HStack {
                        Text(mixActive ? "Mixing -0:05" : "1:07")
                        Spacer()
                        Text("-1:52")
                    }.font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                }.padding(.horizontal, 26)

                HStack(spacing: 40) {
                    Image(systemName: "shuffle")
                    Image(systemName: "backward.fill").font(.system(size: 30))
                    Image(systemName: "play.circle.fill").font(.system(size: 64)).foregroundStyle(AppTheme.accent)
                    Image(systemName: "forward.fill").font(.system(size: 30))
                    Image(systemName: "repeat")
                }.foregroundStyle(AppTheme.onBackground)

                HStack(spacing: 34) {
                    Label("Lyrics", systemImage: "quote.bubble")
                    Label("Shuffle", systemImage: "shuffle")
                    Label("Up next", systemImage: "list.bullet")
                }.font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)

                Spacer()
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { mixActive = true }
    }
}
