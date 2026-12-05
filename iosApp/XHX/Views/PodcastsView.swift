import SwiftUI

struct PodcastsView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: 48)).foregroundStyle(AppTheme.accent)
            Text("Podcasts").font(AppTheme.display(28, weight: .heavy))
                .foregroundStyle(AppTheme.onBackground)
            Text("Podcasts & episodes are never AI-mixed.")
                .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.background)
    }
}
