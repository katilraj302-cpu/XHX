import SwiftUI
import Shared

struct ContentView: View {
    @StateObject private var player = PlayerModel()
    @StateObject private var library = LibraryStore()

    var body: some View {
        RootTabView()
            .environmentObject(player)
            .environmentObject(library)
            .preferredColorScheme(.dark)
            .onAppear { library.loadHomeIfNeeded() }
    }
}
