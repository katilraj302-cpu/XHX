import SwiftUI

struct HomeView: View {
    private let chips = ["Relax", "Romance", "Feel good", "Party"]
    private let songs = [
        Track(id: "1", title: "Don't Worry (feat. Gurlez Akhtar)", artist: "Banda Bamb", duration: 199),
        Track(id: "2", title: "Chitta Kurta (feat. Gurlez Akhtar)", artist: "Jordan Sandhu", duration: 181),
        Track(id: "3", title: "I'ma Do My Thiiing", artist: "Sidhu Moose Wala", duration: 173),
        Track(id: "4", title: "Top Fella", artist: "Banda Bamb", duration: 168),
        Track(id: "5", title: "Diwali Pataka Hits", artist: "Various", duration: 210)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Home").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(chips, id: \.self) { c in
                            Text(c)
                                .font(.system(size: 14, weight: .semibold))
                                .padding(.horizontal, 16).padding(.vertical, 8)
                                .background(AppTheme.surfaceVariant, in: Capsule())
                                .foregroundStyle(AppTheme.onBackground)
                        }
                    }
                }

                Text("Made for you").font(AppTheme.display(20, weight: .bold))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(songs) { t in
                        VStack(alignment: .leading, spacing: 6) {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(AppTheme.brandGradient.opacity(0.85))
                                .aspectRatio(1, contentMode: .fit)
                                .overlay(Image(systemName: "music.note").font(.system(size: 34)).foregroundStyle(.white.opacity(0.9)))
                            Text(t.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                            Text(t.artist).font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 140)
        }
        .background(AppTheme.background)
    }
}
