import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var player: PlayerModel
    @EnvironmentObject var downloads: DownloadManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("AI Mix (beta)") {
                    Toggle("AI Mix (beta)", isOn: $player.aiMixEnabled)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Crossfade: \(Int(player.crossfadeSeconds))s")
                        Slider(value: $player.crossfadeSeconds, in: 4...20, step: 1)
                    }
                    Text("AI 50-second samples ko DJ-set ki tarah mix karta hai (beat-matched, equal-power).")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Playback") {
                    Toggle("Shuffle", isOn: $player.shuffleEnabled)
                    Toggle("Repeat", isOn: $player.repeatAll)
                }

                Section("Music sources") {
                    ForEach(Array(SourceRegistry.shared.all.enumerated()), id: \.offset) { _, s in
                        HStack {
                            Circle().fill(Color(hex: s.accentHex)).frame(width: 10, height: 10)
                            Text(s.displayName)
                            Spacer()
                            Text(s.id).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text("YouTube Music + JioSaavn + SoundCloud. Baaki (Apple/Tidal/Spotify) auth ke saath aage.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Downloads") {
                    HStack { Text("Songs"); Spacer(); Text("\(downloads.downloaded.count)") }
                    HStack { Text("Storage"); Spacer(); Text(byteString(downloads.storageBytes)) }
                    if !downloads.downloaded.isEmpty {
                        Button(role: .destructive) { downloads.removeAll() } label: { Text("Clear all downloads") }
                    }
                }

                Section("About") {
                    HStack { Text("Version"); Spacer(); Text(MixBridge.version) }
                    HStack { Text("Platform"); Spacer(); Text(MixBridge.platform) }
                    HStack { Text("Engine"); Spacer(); Text("AVFoundation") }
                    HStack { Text("AI Mix"); Spacer(); Text("KMP planner + PCM") }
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

    private func byteString(_ bytes: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f.string(fromByteCount: bytes)
    }
}
