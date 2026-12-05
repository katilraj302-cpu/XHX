import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerModel
    @State private var showSettings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Playlists").font(AppTheme.display(30, weight: .heavy)).padding(.top, 8)
                    Spacer()
                    Button { showSettings = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }.buttonStyle(.plain).padding(.top, 8)
                }

                if library.playlists.isEmpty {
                    Text("Playlists from YouTube Music appear here.")
                        .font(.system(size: 13)).foregroundStyle(AppTheme.onSurfaceVariant)
                }

                ForEach(library.playlists) { p in
                    Button {
                        player.setQueue(library.queueForPlaylist(p))
                    } label: {
                        HStack(spacing: 14) {
                            ArtworkTile(title: p.title, url: p.thumbnail)
                                .frame(width: 52, height: 52)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.title).font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(AppTheme.onBackground).lineLimit(1)
                                if !p.subtitle.isEmpty {
                                    Text(p.subtitle).font(.system(size: 12))
                                        .foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                                }
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 160)
        }
        .background(AppTheme.background)
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(player)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section("AI Mix (beta)") {
                    Toggle("AI Mix (beta)", isOn: $player.aiMixEnabled)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Crossfade: \(Int(player.crossfadeSeconds))s")
                        Slider(value: $player.crossfadeSeconds, in: 4...20, step: 1)
                    }
                    Text("AI Mix: 50-second samples, mixed like a DJ set")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("About") {
                    HStack { Text("Version"); Spacer(); Text(MixBridge.version) }
                    HStack { Text("Platform"); Spacer(); Text(MixBridge.platform) }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
