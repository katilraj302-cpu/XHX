import SwiftUI

struct SearchView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @State private var query = ""
    @State private var sourceFilter = "all"

    private var chips: [(id: String, name: String)] {
        [("all", "All")] + SourceRegistry.shared.all.map { ($0.id, $0.displayName) }
    }

    private var results: [YTTrack] {
        sourceFilter == "all" ? library.searchResults
            : library.searchResults.filter { $0.sourceID == sourceFilter }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Search").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.onSurfaceVariant)
                TextField("", text: $query)
                    .placeholder(when: query.isEmpty) {
                        Text("Songs, artists, albums…").foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .foregroundStyle(AppTheme.onBackground)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { library.search(query) }
                if !query.isEmpty {
                    Button { query = ""; library.searchResults = [] } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 12))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(chips.enumerated()), id: \.offset) { _, c in
                        Button { sourceFilter = c.id } label: {
                            Text(c.name)
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(sourceFilter == c.id ? AnyShapeStyle(AppTheme.brandGradient) : AnyShapeStyle(AppTheme.surfaceVariant), in: Capsule())
                                .foregroundStyle(sourceFilter == c.id ? .white : AppTheme.onSurfaceVariant)
                        }.buttonStyle(.plain)
                    }
                }
            }

            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(results) { t in
                        Button {
                            player.playTrack(t, in: results)
                        } label: {
                            HStack(spacing: 12) {
                                ArtworkTile(title: t.title, url: t.thumbnail)
                                    .frame(width: 48, height: 48)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.title).font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                    HStack(spacing: 6) {
                                        Text(t.artist).font(.system(size: 12))
                                            .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                        if t.sourceID != SourceID.youtube {
                                            Text(SourceRegistry.shared.source(t.sourceID)?.displayName ?? t.sourceID)
                                                .font(.system(size: 9, weight: .bold))
                                                .padding(.horizontal, 5).padding(.vertical, 1)
                                                .background(AppTheme.surfaceVariant, in: Capsule())
                                                .foregroundStyle(AppTheme.onSurfaceVariant)
                                        }
                                    }
                                }
                                Spacer()
                                if t.duration > 0 {
                                    Text(time(t.duration)).font(.system(size: 12))
                                        .foregroundStyle(AppTheme.onSurfaceVariant)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if results.isEmpty && !library.loading {
                Spacer()
                Text("Search YouTube Music, JioSaavn, SoundCloud")
                    .foregroundStyle(AppTheme.onSurfaceVariant)
                    .frame(maxWidth: .infinity)
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 160)
        .background(AppTheme.background)
    }

    private func time(_ d: TimeInterval) -> String {
        let s = Int(d); return String(format: "%d:%02d", s / 60, s % 60)
    }
}

extension View {
    func placeholder<Content: View>(when shouldShow: Bool, alignment: Alignment = .leading,
                                    @ViewBuilder placeholder: () -> Content) -> some View {
        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
