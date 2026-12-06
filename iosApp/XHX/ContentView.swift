import SwiftUI
import Shared

struct ContentView: View {
    @StateObject private var player = PlayerModel()
    @StateObject private var library = LibraryStore()
    @StateObject private var history = HistoryStore.shared
    @StateObject private var downloads = DownloadManager.shared
    @StateObject private var playlists = PlaylistStore.shared

    var body: some View {
        RootTabView()
            .environmentObject(player)
            .environmentObject(library)
            .environmentObject(history)
            .environmentObject(downloads)
            .environmentObject(playlists)
            .preferredColorScheme(.dark)
            .onAppear { library.loadHomeIfNeeded() }
    }
}
