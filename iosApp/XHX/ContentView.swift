import SwiftUI
import Shared

struct ContentView: View {
    var body: some View {
        RootTabView()
    }
}

struct CoreInfoView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text("XHX core v" + XhxCore().VERSION)
            Text(PlatformKt.platformName())
        }.font(.footnote).foregroundStyle(.secondary)
    }
}
