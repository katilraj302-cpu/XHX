import SwiftUI

struct QueueView: View {
    @EnvironmentObject var player: PlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var editMode: EditMode = .inactive

    var body: some View {
        NavigationStack {
            List {
                if let cur = player.current {
                    Section(L.t("now_playing")) {
                        row(cur, isCurrent: true)
                    }
                }

                Section(L.t("up_next")) {
                    ForEach(player.upNext) { t in
                        row(t, isCurrent: false)
                            .swipeActions(edge: .leading) {
                                Button {
                                    player.removeFromQueue(t)
                                    player.playNext(t)
                                } label: {
                                    Label(L.t("play_next"), systemImage: "text.line.first.and.arrowtriangle.forward")
                                }.tint(AppTheme.accent)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    player.removeFromQueue(t)
                                } label: {
                                    Label(L.t("remove"), systemImage: "trash")
                                }
                            }
                    }
                    .onDelete { offsets in
                        let items = player.upNext
                        for i in offsets where i < items.count { player.removeFromQueue(items[i]) }
                    }
                    .onMove { offsets, dest in
                        player.moveUpNext(from: offsets, to: dest)
                    }

                    if player.upNext.isEmpty {
                        Text(L.t("error_message_end_of_playlist"))
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .environment(\.editMode, $editMode)
            .navigationTitle(L.t("queue"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !player.upNext.isEmpty {
                        Button {
                            withAnimation { editMode = editMode == .active ? .inactive : .active }
                        } label: {
                            Image(systemName: editMode == .active ? "checkmark" : "arrow.up.arrow.down")
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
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
