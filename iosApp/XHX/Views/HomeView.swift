import SwiftUI

struct HomeView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @ObservedObject private var speedDial = SpeedDialStore.shared
    @AppStorage("xhx.speedDial.on") private var showSpeedDial = true
    var onOpenSearch: () -> Void = {}
    var onSearch: (String) -> Void = { _ in }
    @State private var selectedPlaylist: YTPlaylist?
    @State private var showExplore = false
    @State private var moodCategory: ExploreCategory?
    @State private var speedPlaylist: YTPlaylist?
    @State private var speedArtist: ArtistPin?
    private let chips = ["shelf_relax", "shelf_romance", "shelf_feel_good",
                         "shelf_party", "shelf_workout", "shelf_focus"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(L.t("home"))
                        .font(AppTheme.display(30, weight: .heavy))
                    Spacer()
                    AiMixBadge(enabled: player.aiMixEnabled) {
                        player.aiMixEnabled.toggle()
                    }
                    .padding(.top, 6)
                }
                .padding(.top, 8)

                if showSpeedDial { speedDialRow }
                if showSpeedDial { speedPlaylistRow }
                if showSpeedDial { speedArtistRow }

                Button(action: onOpenSearch) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.onSurfaceVariant)
                        Text(L.t("search_hint")).foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 14).padding(.vertical, 11)
                    .background(AppTheme.surfaceVariant, in: Capsule())
                }
                .buttonStyle(.plain)

                Text(L.t("find_your_mood")).font(AppTheme.display(18, weight: .bold))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(chips, id: \.self) { c in
                            Button { openMood(L.t(c)) } label: {
                                Text(L.t(c))
                                    .font(.system(size: 14, weight: .semibold))
                                    .padding(.horizontal, 16).padding(.vertical, 8)
                                    .background(AppTheme.surfaceVariant, in: Capsule())
                                    .foregroundStyle(AppTheme.onBackground)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let err = library.errorText {
                    Text(err).font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                }

                Button { showExplore = true } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "square.grid.2x2")
                        Text(L.t("explore")).font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12))
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(AppTheme.onBackground)
                }.buttonStyle(.plain)

                if library.homeShelves.isEmpty {
                    Text(L.t("top_picks_for_you")).font(AppTheme.display(20, weight: .bold))

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(library.homeTracks) { t in
                            Button {
                                player.playTrack(t, in: library.homeTracks)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    ArtworkTile(title: t.title, url: t.thumbnail)
                                    Text(t.title).font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                    Text(t.artist).font(.system(size: 12))
                                        .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    ForEach(library.homeShelves) { shelf in
                        HomeShelfView(shelf: shelf) { p in selectedPlaylist = p }
                    }
                }

                if library.loading {
                    HStack(spacing: 8) {
                        ProgressView().tint(AppTheme.accent)
                        Text(L.t("loading_your_library")).font(.system(size: 12))
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 160)
        }
        .background(AppTheme.background)
        .sheet(item: $selectedPlaylist) { p in
            PlaylistDetailView(playlist: p)
        }
        .sheet(isPresented: $showExplore) {
            ExploreView().environmentObject(player)
        }
        .sheet(item: $moodCategory) { c in
            NavigationStack { ExploreCategoryView(category: c) }.environmentObject(player)
        }
        .sheet(item: $speedPlaylist) { p in
            PlaylistDetailView(playlist: p)
        }
        .sheet(item: $speedArtist) { a in
            NavigationStack { ArtistView(name: a.name) }.environmentObject(player)
        }
    }

    /// Dial's speed dial — quick-tap pinned tracks at the top of Home.
    @ViewBuilder
    private var speedDialRow: some View {
        if !speedDial.pins.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L.t("speed_dial_pins"))
                    .font(AppTheme.display(18, weight: .bold))
                    .foregroundStyle(AppTheme.onBackground)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(speedDial.pins) { t in
                            speedDialTile(t)
                        }
                    }
                }
            }
        }
    }

    private func speedDialTile(_ t: YTTrack) -> some View {
        VStack(spacing: 6) {
            ArtworkTile(title: t.title, url: t.thumbnail)
                .frame(width: 64, height: 64)
            Text(t.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.onBackground)
                .lineLimit(1).frame(width: 72)
        }
        .contentShape(Rectangle())
        .onTapGesture { player.playTrack(t, in: speedDial.pins) }
        .contextMenu {
            Button(role: .destructive) { speedDial.remove(t) } label: {
                Label(L.t("remove_from_speed_dial"), systemImage: "pin.slash")
            }
        }
    }

    /// Pinned playlists / albums under the track speed dial.
    @ViewBuilder
    private var speedPlaylistRow: some View {
        if !speedDial.playlistPins.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L.t("speed_dial_source"))
                    .font(AppTheme.display(18, weight: .bold))
                    .foregroundStyle(AppTheme.onBackground)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(speedDial.playlistPins) { p in
                            speedPlaylistTile(p)
                        }
                    }
                }
            }
        }
    }

    private func speedPlaylistTile(_ p: YTPlaylist) -> some View {
        VStack(spacing: 6) {
            ArtworkTile(title: p.title, url: p.thumbnail)
                .frame(width: 64, height: 64)
            Text(p.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.onBackground)
                .lineLimit(1).frame(width: 72)
        }
        .contentShape(Rectangle())
        .onTapGesture { speedPlaylist = p }
        .contextMenu {
            Button(role: .destructive) { speedDial.removePlaylist(p) } label: {
                Label(L.t("remove_from_speed_dial"), systemImage: "pin.slash")
            }
        }
    }

    /// Pinned artists under the playlist speed dial.
    @ViewBuilder
    private var speedArtistRow: some View {
        if !speedDial.artistPins.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L.t("speed_dial_grid"))
                    .font(AppTheme.display(18, weight: .bold))
                    .foregroundStyle(AppTheme.onBackground)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(speedDial.artistPins) { a in
                            speedArtistTile(a)
                        }
                    }
                }
            }
        }
    }

    private func speedArtistTile(_ a: ArtistPin) -> some View {
        VStack(spacing: 6) {
            ArtworkTile(title: a.name, url: a.thumbURL)
                .clipShape(Circle())
                .frame(width: 64, height: 64)
            Text(a.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppTheme.onBackground)
                .lineLimit(1).frame(width: 72)
        }
        .contentShape(Rectangle())
        .onTapGesture { speedArtist = a }
        .contextMenu {
            Button(role: .destructive) { speedDial.removeArtist(a) } label: {
                Label(L.t("remove_from_speed_dial"), systemImage: "pin.slash")
            }
        }
    }

    /// Tapping a mood chip opens the matching mood feed; falls back to a search.
    private func openMood(_ name: String) {
        let needle = name.lowercased()
        Task {
            if let cats = try? await InnerTube.shared.moodGenres(),
               let match = cats.first(where: { $0.title.lowercased().contains(needle) }) {
                moodCategory = match
            } else {
                onSearch(name)
            }
        }
    }
}

/// One titled carousel on the Home page (tracks and/or playlists).
struct HomeShelfView: View {
    let shelf: HomeShelf
    var onPlaylistTap: (YTPlaylist) -> Void = { _ in }
    @EnvironmentObject var player: PlayerModel

    private let tile: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !shelf.title.isEmpty {
                HStack {
                    Text(shelf.title).font(AppTheme.display(20, weight: .bold))
                    Spacer()
                    if !shelf.tracks.isEmpty {
                        Button {
                            player.shuffleEnabled = true
                            player.playTrack(shelf.tracks.randomElement() ?? shelf.tracks[0], in: shelf.tracks)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "shuffle").font(.system(size: 12, weight: .bold))
                                Text(L.t("shuffle")).font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                        }.buttonStyle(.plain)
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(shelf.playlists) { p in
                        Button { onPlaylistTap(p) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkTile(title: p.title, url: p.thumbnail).frame(width: tile)
                                Text(p.title).font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                Text(p.subtitle).font(.system(size: 11))
                                    .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                            }
                            .frame(width: tile)
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(shelf.tracks) { t in
                        Button { player.playTrack(t, in: shelf.tracks) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkTile(title: t.title, url: t.thumbnail).frame(width: tile)
                                Text(t.title).font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                Text(t.artist).font(.system(size: 11))
                                    .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                            }
                            .frame(width: tile)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct ArtworkTile: View {
    let title: String
    let url: URL?

    var body: some View {
        Group {
            if let url = url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img): img.resizable().scaledToFill()
                    default: placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var placeholder: some View {
        ZStack {
            AppTheme.brandGradient
            Image(systemName: "music.note")
                .font(.system(size: 30))
                .foregroundStyle(.white.opacity(0.92))
        }
    }
}

struct AiMixBadge: View {
    let enabled: Bool
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 5) {
                Image(systemName: "waveform.badge.magnifyingglass").font(.system(size: 11))
                Text(enabled ? L.t("ai_mix") : L.t("ai_mix_stopped")).font(.system(size: 11, weight: .bold))
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(enabled ? AnyShapeStyle(AppTheme.brandGradient) : AnyShapeStyle(AppTheme.surfaceVariant), in: Capsule())
            .foregroundStyle(enabled ? .white : AppTheme.onSurfaceVariant)
        }
        .buttonStyle(.plain)
    }
}
