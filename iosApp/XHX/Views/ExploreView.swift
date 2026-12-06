import SwiftUI

/// YouTube Music "Moods & moments" + "Genres", mirroring Dial's Explore page.
struct ExploreView: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss

    @State private var categories: [ExploreCategory] = []
    @State private var loading = true
    @State private var failed = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    if loading {
                        ProgressView().tint(AppTheme.accent).padding(.top, 40)
                    } else if failed {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 36)).foregroundStyle(AppTheme.onSurfaceVariant)
                            Button(L.t("retry")) { Task { await load() } }
                                .foregroundStyle(AppTheme.accent)
                        }.padding(.top, 60)
                    } else if categories.isEmpty {
                        Text(L.t("no_results")).font(.system(size: 14))
                            .foregroundStyle(AppTheme.onSurfaceVariant).padding(.top, 60)
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(categories) { c in
                                NavigationLink(value: c) {
                                    Text(c.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(2).minimumScaleFactor(0.8)
                                        .frame(maxWidth: .infinity, minHeight: 84, alignment: .bottomLeading)
                                        .padding(12)
                                        .background(AppTheme.brandGradient, in: RoundedRectangle(cornerRadius: 14))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle(L.t("explore"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: ExploreCategory.self) { c in
                ExploreCategoryView(category: c)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .task { await load() }
    }

    private func load() async {
        loading = true; failed = false
        do {
            categories = try await InnerTube.shared.moodGenres()
            if categories.isEmpty { failed = false }
        } catch {
            failed = true
        }
        loading = false
    }
}

/// Playlists inside one mood / genre.
struct ExploreCategoryView: View {
    let category: ExploreCategory
    @EnvironmentObject var player: PlayerModel

    @State private var playlists: [YTPlaylist] = []
    @State private var tracks: [YTTrack] = []
    @State private var loading = true
    @State private var selected: YTPlaylist?

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            ScrollView {
                if loading {
                    ProgressView().tint(AppTheme.accent).padding(.top, 40)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(playlists) { p in
                            Button { selected = p } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    ArtworkTile(title: p.title, url: p.thumbnail)
                                    Text(p.title).font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                    if !p.subtitle.isEmpty {
                                        Text(p.subtitle).font(.system(size: 12))
                                            .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                    }
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(16)

                    if !tracks.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.t("songs")).font(AppTheme.display(18, weight: .bold))
                                .padding(.horizontal, 16).padding(.top, 6)
                            ForEach(tracks) { t in
                                Button { player.playTrack(t, in: tracks) } label: {
                                    HStack(spacing: 12) {
                                        ArtworkTile(title: t.title, url: t.thumbnail).frame(width: 48, height: 48)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(t.title).font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(player.current?.id == t.id ? AppTheme.accent : AppTheme.onBackground)
                                                .lineLimit(1)
                                            Text(t.artist).font(.system(size: 12))
                                                .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 16).padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }
                    }

                    if playlists.isEmpty && tracks.isEmpty {
                        Text(L.t("no_results")).font(.system(size: 14))
                            .foregroundStyle(AppTheme.onSurfaceVariant).padding(.top, 40)
                    }
                }
            }
            .padding(.bottom, 140)
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { p in PlaylistDetailView(playlist: p) }
        .task { await load() }
    }

    private func load() async {
        loading = true
        if let r = try? await InnerTube.shared.browseItems(browseId: category.browseId, params: category.params) {
            playlists = r.playlists
            tracks = r.tracks
        }
        loading = false
    }
}
