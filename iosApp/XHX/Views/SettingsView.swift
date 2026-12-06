import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var downloads: DownloadManager
    @EnvironmentObject var history: HistoryStore
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc: JSONDocument?
    @State private var status: String?
    @State private var statusIsError = false
    @AppStorage("xhx.loudness") private var loudness = false
    @AppStorage("xhx.speedDial.on") private var showSpeedDial = true
    @AppStorage("xhx.dontRepeatSongs") private var dontRepeatSongs = false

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
                    Toggle(L.t("dont_repeat_songs"), isOn: $dontRepeatSongs)
                    Text(L.t("dont_repeat_songs_subtitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                    Toggle(L.t("speed_dials_setting"), isOn: $showSpeedDial)
                    Text(L.t("speed_dials_setting_subtitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                    Picker(selection: $player.repeatMode) {
                        Text(L.t("repeat_off")).tag(PlayerModel.RepeatMode.off)
                        Text(L.t("repeat_all")).tag(PlayerModel.RepeatMode.all)
                        Text(L.t("repeat_one")).tag(PlayerModel.RepeatMode.one)
                    } label: {
                        Text(L.t("repeat_all"))
                    }
                    Picker(selection: Binding(
                        get: { player.playbackRate },
                        set: { player.setRate($0) }
                    )) {
                        Text("0.5×").tag(Float(0.5))
                        Text("1×").tag(Float(1.0))
                        Text("1.25×").tag(Float(1.25))
                        Text("1.5×").tag(Float(1.5))
                        Text("2×").tag(Float(2.0))
                    } label: {
                        Image(systemName: "speedometer")
                    }
                }

                // MARK: Audio quality
                Section(L.t("audio_quality")) {
                    Picker(selection: Binding(
                        get: { player.audioQuality },
                        set: { player.setAudioQuality($0) }
                    )) {
                        Text(L.t("low")).tag(AudioQuality.low)
                        Text(L.t("medium")).tag(AudioQuality.medium)
                        Text(L.t("high")).tag(AudioQuality.high)
                    } label: {
                        Text(L.t("audio_quality"))
                    }
                }

                // MARK: Equalizer
                Section(L.t("equalizer")) {
                    NavigationLink {
                        EqualizerView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("equalizer"))
                            Text(L.t("equalizer_subtitle"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Toggle(L.t("loudness_normalization"), isOn: $loudness)
                    Text(L.t("loudness_normalization_subtitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                }

                // MARK: Sources
                Section(L.t("sources")) {
                    NavigationLink {
                        SourcesView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("sources"))
                            Text(L.t("sources_subtitle")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                // MARK: Downloads
                Section(L.t("downloads")) {
                    HStack { Text(L.t("songs")); Spacer(); Text("\(downloads.downloaded.count)") }
                    HStack { Text(L.t("storage_usage")); Spacer(); Text(byteString(downloads.storageBytes)) }
                    Picker(selection: $downloads.downloadQuality) {
                        Text(L.t("low")).tag(AudioQuality.low)
                        Text(L.t("medium")).tag(AudioQuality.medium)
                        Text(L.t("high")).tag(AudioQuality.high)
                    } label: {
                        Text(L.t("download_quality"))
                    }
                    Text(L.f("download_quality_subtitle", L.t("high")))
                        .font(.footnote).foregroundStyle(.secondary)
                    if !downloads.downloaded.isEmpty {
                        Button(role: .destructive) { downloads.removeAll() } label: { Text(L.t("clear_song_cache")) }
                    }
                    Button { URLCache.shared.removeAllCachedResponses() } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("clear_image_cache"))
                            Text(L.t("clear_image_cache_subtitle")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                // MARK: Data (import / export)
                Section(L.t("advanced_options")) {
                    Button { exportNow() } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("export_data"))
                            Text(L.t("export_data_subtitle")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Button { showImporter = true } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("import_data"))
                            Text(L.t("import_data_subtitle")).font(.caption).foregroundStyle(.secondary)
                        }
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
            .fileExporter(isPresented: $showExporter, document: exportDoc,
                          contentType: .json, defaultFilename: "XHX-backup") { result in
                switch result {
                case .success: status = L.f("export_succeeded", "XHX"); statusIsError = false
                case .failure(let e): status = L.f("export_failed", e.localizedDescription); statusIsError = true
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .alert(status ?? "", isPresented: Binding(get: { status != nil },
                                                     set: { if !$0 { status = nil } })) {
                Button(L.t("done")) { status = nil }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Actions

    private func exportNow() {
        let settings = Backup.Settings(aiMixEnabled: player.aiMixEnabled,
                                       crossfadeSeconds: player.crossfadeSeconds,
                                       shuffleEnabled: player.shuffleEnabled,
                                       repeatAll: player.repeatAll)
        let backup = BackupService.make(current: settings, history: history,
                                        recentSearches: library.recentSearches)
        guard let data = try? BackupService.encode(backup) else {
            status = L.f("export_failed", "encode"); statusIsError = true; return
        }
        exportDoc = JSONDocument(data: data)
        showExporter = true
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url),
                  let backup = try? BackupService.decode(data) else {
                status = L.f("import_failed", L.t("no_results")); statusIsError = true; return
            }
            history.restore(backup)
            library.recentSearches = backup.recentSearches
            if let s = backup.settings {
                player.aiMixEnabled = s.aiMixEnabled
                player.crossfadeSeconds = s.crossfadeSeconds
                player.shuffleEnabled = s.shuffleEnabled
                player.repeatAll = s.repeatAll
                player.repeatMode = s.repeatAll ? .all : .off
            }
            status = L.f("import_succeeded", "XHX", "1"); statusIsError = false
        case .failure(let e):
            status = L.f("import_failed", e.localizedDescription); statusIsError = true
        }
    }

    private func byteString(_ bytes: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f.string(fromByteCount: bytes)
    }
}

/// A JSON file wrapper used by the export sheet.
struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
