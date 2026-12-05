import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel

    private struct Item: Identifiable { let id: String; let icon: String }

    private let items: [Item] = [
        Item(id: "Playlists", icon: "square.stack.fill"),
        Item(id: "Songs", icon: "music.note"),
        Item(id: "Albums", icon: "opticaldisc.fill"),
        Item(id: "Artists", icon: "person.2.fill"),
        Item(id: "Downloaded", icon: "arrow.down.circle.fill"),
        Item(id: "Liked", icon: "heart.fill")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Library").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                ForEach(items) { item in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 10).fill(AppTheme.surfaceVariant)
                            .frame(width: 46, height: 46)
                            .overlay(Image(systemName: item.icon).foregroundStyle(AppTheme.accent))
                        Text(item.id).font(.system(size: 16, weight: .medium))
                            .foregroundStyle(AppTheme.onBackground)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if item.id == "Songs" && !library.homeTracks.isEmpty {
                            player.setQueue(library.homeTracks)
                        }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 160)
        }
        .background(AppTheme.background)
    }
}
