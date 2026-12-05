import SwiftUI

struct PodcastsView: View {
    @EnvironmentObject var player: PlayerModel
    @State private var query = ""
    @State private var shows: [PodcastShow] = []
    @State private var loading = false
    @State private var selected: PodcastShow?

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Podcasts").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)

                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.onSurfaceVariant)
                            TextField("Podcast search karo…", text: $query)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .foregroundStyle(AppTheme.onBackground)
                                .onSubmit { Task { await runSearch() } }
                            if loading { ProgressView().tint(AppTheme.accent) }
                        }
                        .padding(10)
                        .background(AppTheme.surfaceVariant, in: RoundedRectangle(cornerRadius: 12))

                        ForEach(shows) { show in
                            Button { selected = show } label: {
                                HStack(spacing: 14) {
                                    ArtworkTile(title: show.name, url: show.artwork).frame(width: 56, height: 56)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(show.name).font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(AppTheme.onBackground).lineLimit(2)
                                        Text(show.artist).font(.system(size: 12))
                                            .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                    }
                                    Spacer()
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        if shows.isEmpty && !loading {
                            Text("Koi podcast search karo — dus lakh+ shows iTunes se.")
                                .font(.system(size: 13)).foregroundStyle(AppTheme.onSurfaceVariant)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 160)
                }
            }
            .navigationDestination(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
                if let s = selected { EpisodeListView(show: s) }
            }
        }
    }

    private func runSearch() async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return }
        loading = true
        shows = await PodcastService.shared.search(q)
        loading = false
    }
}

struct EpisodeListView: View {
    let show: PodcastShow
    @EnvironmentObject var player: PlayerModel
    @State private var episodes: [PodcastEpisode] = []
    @State private var loading = true

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            if loading {
                ProgressView().tint(AppTheme.accent)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(episodes) { e in
                            Button { play(e) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "play.circle.fill").font(.system(size: 26)).foregroundStyle(AppTheme.accent)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(e.title).font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(AppTheme.onBackground).lineLimit(2)
                                        if !e.date.isEmpty {
                                            Text(e.date).font(.system(size: 11)).foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        if episodes.isEmpty {
                            Text("Is show me episodes nahi mile.").font(.system(size: 13))
                                .foregroundStyle(AppTheme.onSurfaceVariant).padding(.top, 20)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 140)
                }
            }
        }
        .navigationTitle(show.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let feed = show.feed { episodes = await PodcastService.shared.episodes(feed: feed) }
            loading = false
        }
    }

    private func play(_ e: PodcastEpisode) {
        guard let url = e.audio else { return }
        let track = YTTrack(id: "\(SourceID.podcast):\(e.id)", title: e.title, artist: show.name,
                            duration: e.duration, thumbnail: show.artwork)
        SourceRegistry.shared.registerDirect(track, audio: PlayableAudio(url: url, mimeType: "audio/mpeg", bitrate: 0, approxDuration: e.duration))
        let list = episodes.map {
            YTTrack(id: "\(SourceID.podcast):\($0.id)", title: $0.title, artist: show.name, duration: $0.duration, thumbnail: show.artwork)
        }
        for (t, ep) in zip(list, episodes) {
            if let u = ep.audio {
                SourceRegistry.shared.registerDirect(t, audio: PlayableAudio(url: u, mimeType: "audio/mpeg", bitrate: 0, approxDuration: ep.duration))
            }
        }
        player.playTrack(track, in: list)
    }
}
