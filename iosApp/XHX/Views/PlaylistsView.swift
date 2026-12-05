import SwiftUI

struct PlaylistsView: View {
    private let playlists = [
        Playlist(id: "1", name: "Banda Bamb", subtitle: "Playlist", trackCount: 24),
        Playlist(id: "2", name: "Diwali Pataka Hits", subtitle: "Playlist", trackCount: 40),
        Playlist(id: "3", name: "WYTB", subtitle: "Playlist", trackCount: 18)
    ]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Playlists").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                ForEach(playlists) { p in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 10).fill(AppTheme.brandGradient)
                            .frame(width: 52, height: 52)
                            .overlay(Image(systemName: "music.note.list").foregroundStyle(.white))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(p.name).font(.system(size: 16, weight: .semibold))
                            Text("\(p.subtitle) · \(p.trackCount) songs").font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                        }
                        Spacer()
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 140)
        }
        .background(AppTheme.background).foregroundStyle(AppTheme.onBackground)
    }
}
