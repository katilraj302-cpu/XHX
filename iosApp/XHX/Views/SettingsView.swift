import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var downloads: DownloadManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Account & integrations
                Section {
                    HStack {
                        Circle().fill(AppTheme.brandGradient).frame(width: 28, height: 28)
                            .overlay(Text("D").font(.headline).foregroundStyle(.white))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("accounts")).font(.body)
                            Text(L.t("account_plan_free")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(L.t("account_profiles_help"))
                        .font(.footnote).foregroundStyle(.secondary)
                } header: {
                    Text(L.t("account_integrations"))
                }

                // MARK: Appearance
                Section(L.t("appearance")) {
                    HStack {
                        Text(L.t("theme"))
                        Spacer()
                        Text(L.t("dark")).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text(L.t("language"))
                        Spacer()
                        Text(L.currentLanguageName).foregroundStyle(.secondary)
                    }
                }

                // MARK: AI Mix
                Section(L.t("ai_mix")) {
                    Toggle(L.t("ai_mix"), isOn: $player.aiMixEnabled)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(L.t("crossfade")): \(Int(player.crossfadeSeconds))s")
                        Slider(value: $player.crossfadeSeconds, in: 4...20, step: 1)
                    }
                    Text(L.t("crossfade_subtitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                }

                // MARK: Playback
                Section(L.t("playback")) {
                    Toggle(L.t("shuffle"), isOn: $player.shuffleEnabled)
                    Toggle(L.t("repeat_all"), isOn: $player.repeatAll)
                }

                // MARK: Equalizer
                Section(L.t("playback")) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("equalizer"))
                        Text(L.t("equalizer_subtitle"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                // MARK: Sources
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

                // MARK: Downloads
                Section(L.t("downloads")) {
                    HStack { Text(L.t("songs")); Spacer(); Text("\(downloads.downloaded.count)") }
                    HStack { Text(L.t("storage_usage")); Spacer(); Text(byteString(downloads.storageBytes)) }
                    if !downloads.downloaded.isEmpty {
                        Button(role: .destructive) { downloads.removeAll() } label: { Text(L.t("clear_song_cache")) }
                    }
                }

                // MARK: Data
                Section(L.t("advanced_options")) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("export_data"))
                        Text(L.t("export_data_subtitle")).font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("import_data"))
                        Text(L.t("import_data_subtitle")).font(.caption).foregroundStyle(.secondary)
                    }
                }

                // MARK: About
                Section {
                    HStack { Text("Version"); Spacer(); Text(MixBridge.version) }
                    HStack { Text("Platform"); Spacer(); Text(MixBridge.platform) }
                    HStack { Text("Engine"); Spacer(); Text("AVFoundation") }
                    HStack { Text(L.t("ai_mix")); Spacer(); Text("KMP planner + PCM") }
                } header: {
                    Text("About")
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
