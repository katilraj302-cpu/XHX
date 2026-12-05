import SwiftUI
import Shared

struct ContentView: View {
    var body: some View {
        VStack(spacing: 14) {
            Text("XHX")
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Dial ka iOS version")
                .foregroundStyle(.secondary)
            Text(PlatformKt.platformName())
                .font(.footnote)
                .foregroundStyle(.tertiary)
            Text("core v" + XhxCore().VERSION)
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
        .padding()
    }
}
