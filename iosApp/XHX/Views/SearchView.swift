import SwiftUI

struct SearchView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @State private var query = ""
    @State private var sourceFilter = "all"
    @State private var scope: InnerTube.Scope = .songs
    @State private var selectedPlaylist: YTPlaylist?

    private var scopes: [(InnerTube.Scope, String)] {
        [(.songs, L.t("songs")), (.albums, L.t("albums")), (.playlists, L.t("playlists"))]
    }

    private var chips: [(id: String, name: String)] {
        [("all", L.t("library_source_all"))] + SourceRegistry.shared.all.map { ($0.id, $0.displayName) }
    }

    private var results: [YTTrack] {
        sourceFilter == "all" ? library.searchResults
            : library.searchResults.filter { $0.sourceID == sourceFilter }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("search")).font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.onSurfaceVariant)
                TextField("", text: $query)
                    .placeholder(when: query.isEmpty) {
                        Text(L.t("search_hint")).foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .foregroundStyle(AppTheme.onBackground)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { runSearch() }
                if !query.isEmpty {
                    Button { query = ""; library.searchResults = []; library.searchPlaylists = [] } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 12))

            // Type scope: Songs / Albums / Playlists
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(scopes.enumerated()), id: \.offset) { _, s in
                        Button {
                            scope = s.0
                            if !trimmedQuery.isEmpty { runSearch() }
                        } label: {
                            Text(s.1)
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(scope == s.0 ? AnyShapeStyle(AppTheme.brandGradient) : AnyShapeStyle(AppTheme.surfaceVariant), in: Capsule())
                                .foregroundStyle(scope == s.0 ? .white : AppTheme.onSurfaceVariant)
                        }.buttonStyle(.plain)
                    }
                }
            }

            if scope == .songs {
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
            }

            if trimmedQuery.isEmpty && !library.recentSearches.isEmpty {
                HStack {
                    Text(L.t("recent_searches")).font(AppTheme.display(16, weight: .bold))
                        .foregroundStyle(AppTheme.onBackground)
                    Spacer()
                    Button(L.t("clear_search")) { library.clearRecentSearches() }
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(AppTheme.accent)
                }
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(library.recentSearches, id: \.self) { q in
                            Button { query = q; runSearch() } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .foregroundStyle(AppTheme.onSurfaceVariant)
                                    Text(q).foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                    Spacer()
                                    Image(systemName: "arrow.up.left")
                                        .font(.system(size: 13)).foregroundStyle(AppTheme.onSurfaceVariant)
                                }
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else if scope == .songs {
                tracksList
            } else {
                playlistsList
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 160)
        .background(AppTheme.background)
        .sheet(item: $selectedPlaylist) { p in PlaylistDetailView(playlist: p) }
    }

    private var tracksList: some View {
        Group {
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(results) { t in
                        Button { player.playTrack(t, in: results) } label: {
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
            emptyState
        }
    }

    private var playlistsList: some View {
        Group {
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(library.searchPlaylists) { p in
                        Button { selectedPlaylist = p } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkTile(title: p.title, url: p.thumbnail)
                                Text(p.title).font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                if !p.subtitle.isEmpty {
                                    Text(p.subtitle).font(.system(size: 11))
                                        .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            emptyState
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        let empty = scope == .songs ? results.isEmpty : library.searchPlaylists.isEmpty
        if empty && !library.loading {
            Spacer()
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 34)).foregroundStyle(AppTheme.onSurfaceVariant)
                Text(trimmedQuery.isEmpty ? L.t("search_empty")
                                          : (library.errorText ?? L.t("search_empty")))
                    .foregroundStyle(AppTheme.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            Spacer()
        }
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private func runSearch() {
        library.search(query, scope: scope)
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
