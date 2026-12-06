import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var downloads: DownloadManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section(L.t("ai_mix")) {
                    Toggle(L.t("ai_mix"), isOn: $player.aiMixEnabled)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(L.t("crossfade")): \(L.f("mix_view_seconds", Int(player.crossfadeSeconds)))")
                        Slider(value: $player.crossfadeSeconds, in: 4...20, step: 1)
                    }
                    Text(L.t("crossfade_subtitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section(L.t("playback")) {
                    Toggle(L.t("shuffle"), isOn: $player.shuffleEnabled)
                    Toggle(L.t("repeat_all"), isOn: $player.repeatAll)
                }

                Section(L.t("sources")) {
                    ForEach(Array(SourceRegistry.shared.all.enumerated()), id: \.offset) { _, s in
                        HStack {
                            Circle().fill(Color(hex: s.accentHex)).frame(width: 10, height: 10)
                            Text(s.displayName)
                            Spacer()
                            Text(s.id).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(L.t("sources_order_header"))
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section(L.t("downloads")) {
                    HStack { Text(L.t("songs")); Spacer(); Text("\(downloads.downloaded.count)") }
                    HStack { Text(L.t("storage_usage")); Spacer(); Text(byteString(downloads.storageBytes)) }
                    if !downloads.downloaded.isEmpty {
                        Button(role: .destructive) { downloads.removeAll() } label: { Text(L.t("clear_song_cache")) }
                    }
                }

                Section("About") {
                    HStack { Text("Version"); Spacer(); Text(MixBridge.version) }
                    HStack { Text("Platform"); Spacer(); Text(MixBridge.platform) }
                    HStack { Text("Engine"); Spacer(); Text("AVFoundation") }
                    HStack { Text("AI Mix"); Spacer(); Text("KMP planner + PCM") }
                }
            }
            .navigationTitle(L.t("settings"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("done")) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func byteString(_ bytes: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f.string(fromByteCount: bytes)
    }
}
