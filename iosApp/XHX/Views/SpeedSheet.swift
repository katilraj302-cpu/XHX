import SwiftUI

/// Dial's playback-speed picker (0.5× – 2×), applied live to the active player.
struct SpeedSheet: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss

    private let rates: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        NavigationStack {
            List {
                Section(L.t("playback")) {
                    ForEach(rates, id: \.self) { r in
                        Button {
                            player.setRate(r)
                            dismiss()
                        } label: {
                            HStack {
                                Text(label(r))
                                Spacer()
                                if abs(player.playbackRate - r) < 0.001 {
                                    Image(systemName: "checkmark").foregroundStyle(AppTheme.accent)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(L.t("playback"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func label(_ r: Float) -> String {
        r == Float(Int(r)) ? "\(Int(r))x" : String(format: "%.2fx", r)
    }
}
