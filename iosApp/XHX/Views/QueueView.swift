import SwiftUI

struct QueueView: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if let cur = player.current {
                            Text("NOW PLAYING").font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.onSurfaceVariant).padding(.top, 8)
                            row(cur, isCurrent: true)
                            Text("UP NEXT").font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppTheme.onSurfaceVariant).padding(.top, 14)
                        }
                        ForEach(player.upNext) { t in
                            row(t, isCurrent: false)
                        }
                        if player.upNext.isEmpty && player.current == nil {
                            Text("Queue khali hai.").font(.system(size: 14))
                                .foregroundStyle(AppTheme.onSurfaceVariant).padding(.top, 20)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 40)
                }
            }
            .navigationTitle("Up next")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func row(_ t: YTTrack, isCurrent: Bool) -> some View {
        Button {
            if !isCurrent { player.playUpNext(t) }
        } label: {
            HStack(spacing: 12) {
                ArtworkTile(title: t.title, url: t.thumbnail).frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).font(.system(size: 15, weight: isCurrent ? .bold : .semibold))
                        .foregroundStyle(isCurrent ? AppTheme.accent : AppTheme.onBackground).lineLimit(1)
                    Text(t.artist).font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant).lineLimit(1)
                }
                Spacer()
                if isCurrent { Image(systemName: "waveform").foregroundStyle(AppTheme.accent) }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
