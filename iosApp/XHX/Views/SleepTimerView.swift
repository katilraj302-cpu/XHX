import SwiftUI

/// Dial's "Sleep timer" — stop playback after a chosen number of minutes,
/// with a custom duration and a live countdown for the active timer.
struct SleepTimerView: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var customMinutes: Double = 20

    private let presets = [5, 10, 15, 30, 45, 60, 90]

    var body: some View {
        NavigationStack {
            List {
                if player.sleepTimerEndsAt != nil {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L.t("sleep_timer")).font(.headline)
                            Text(countdown).font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.accent)
                        }
                        Button(role: .destructive) { player.cancelSleepTimer() } label: {
                            Text(L.t("turn_off_timer"))
                        }
                    }
                }

                Section(L.t("minutes")) {
                    ForEach(presets, id: \.self) { m in
                        Button {
                            player.setSleepTimer(minutes: m)
                            dismiss()
                        } label: {
                            HStack {
                                Text("\(m)")
                                Spacer()
                                if isActive(m) { Image(systemName: "checkmark").foregroundStyle(AppTheme.accent) }
                            }
                        }
                    }
                }

                Section(L.t("sleep_timer_custom")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(Int(customMinutes)) \(L.t("minutes"))")
                            .font(.system(size: 14, weight: .semibold))
                        Slider(value: $customMinutes, in: 1...180, step: 1)
                    }
                    Button {
                        player.setSleepTimer(minutes: Int(customMinutes))
                        dismiss()
                    } label: {
                        Text(L.t("start_sleep_timer"))
                    }
                }
            }
            .navigationTitle(L.t("sleep_timer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.t("cancel")) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func isActive(_ m: Int) -> Bool {
        guard let ends = player.sleepTimerEndsAt else { return false }
        return abs(ends.timeIntervalSinceNow - Double(m) * 60) < 30
    }

    private var countdown: String {
        let t = max(0, Int(player.sleepTimerRemaining))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
}
