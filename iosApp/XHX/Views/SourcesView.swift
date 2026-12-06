import SwiftUI

/// "Sources, tried in this order" — drag to reorder the fallback chain, like Dial.
struct SourcesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var sources: [MusicSource] = SourceRegistry.shared.all

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                List {
                    Section {
                        ForEach(sources, id: \.id) { s in
                            HStack(spacing: 12) {
                                Circle().fill(Color(hex: s.accentHex)).frame(width: 10, height: 10)
                                Text(s.displayName).foregroundStyle(AppTheme.onBackground)
                                Spacer()
                                Text(s.id).font(.caption).foregroundStyle(.secondary)
                            }
                            .listRowBackground(AppTheme.surface)
                        }
                        .onMove { from, to in
                            sources.move(fromOffsets: from, toOffset: to)
                            SourceRegistry.shared.move(from: from, to: to)
                        }
                    } header: {
                        Text(L.t("sources_order_header"))
                    } footer: {
                        Text(L.t("sources_order_footer"))
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle(L.t("sources"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }
}
