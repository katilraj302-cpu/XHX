import SwiftUI

struct LibraryView: View {
    private let items = ["Playlists", "Songs", "Albums", "Artists", "Downloaded", "Liked"]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Library").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                ForEach(items, id: \.self) { i in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 10).fill(AppTheme.surfaceVariant)
                            .frame(width: 46, height: 46)
                            .overlay(Image(systemName: "square.stack.fill").foregroundStyle(AppTheme.accent))
                        Text(i).font(.system(size: 16, weight: .medium))
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .padding(.vertical, 6)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 140)
        }
        .background(AppTheme.background).foregroundStyle(AppTheme.onBackground)
    }
}
