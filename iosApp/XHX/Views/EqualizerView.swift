import SwiftUI

/// The real equalizer screen: on/off, presets, 7 bands and balance, matching Dial.
struct EqualizerView: View {
    @StateObject private var eq = PlayerEqualizer.shared
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible()), GridItem(.flexible()),
                           GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Text(L.t("equalizer_subtitle"))
                                .font(.system(size: 13)).foregroundStyle(AppTheme.onSurfaceVariant)
                            Spacer()
                            Toggle("", isOn: Binding(get: { eq.enabled }, set: { eq.setEnabled($0) }))
                                .labelsHidden().tint(AppTheme.accent)
                        }

                        Text(L.t("equalizer_preset")).font(AppTheme.display(18, weight: .bold))
                            .foregroundStyle(AppTheme.onBackground)

                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(PlayerEqualizer.Preset.allCases.filter { $0 != .custom }) { p in
                                Button { eq.select(p) } label: {
                                    Text(L.t(p.labelKey))
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .padding(.horizontal, 4)
                                        .background(eq.preset == p ? AppTheme.brandGradient : AppTheme.surfaceVariant)
                                        .foregroundStyle(eq.preset == p ? .white : AppTheme.onBackground)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }.buttonStyle(.plain)
                            }
                        }

                        Text(L.t("equalizer_bands")).font(AppTheme.display(18, weight: .bold))
                            .foregroundStyle(AppTheme.onBackground).padding(.top, 4)

                        VStack(spacing: 10) {
                            ForEach(0..<PlayerEqualizer.bandCount, id: \.self) { i in
                                HStack(spacing: 12) {
                                    Text(bandLabel(i))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(AppTheme.onSurfaceVariant)
                                        .frame(width: 46, alignment: .leading)
                                    Slider(value: Binding(
                                        get: { eq.gains[i] },
                                        set: { eq.setGain($0, at: i) }
                                    ), in: -12...12, step: 0.5).tint(AppTheme.accent)
                                    Text(String(format: "%+.1f", eq.gains[i]))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(AppTheme.onSurfaceVariant)
                                        .frame(width: 42, alignment: .trailing)
                                }
                            }
                        }
                        .disabled(!eq.enabled)
                        .opacity(eq.enabled ? 1 : 0.5)

                        Text(L.t("equalizer_bands_footer"))
                            .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)

                        Text(L.t("equalizer_balance")).font(AppTheme.display(18, weight: .bold))
                            .foregroundStyle(AppTheme.onBackground).padding(.top, 4)

                        HStack(spacing: 10) {
                            Text(L.t("equalizer_balance_left")).font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.onSurfaceVariant)
                            Slider(value: Binding(get: { eq.balance }, set: { eq.setBalance($0) }),
                                   in: -1...1, step: 0.1).tint(AppTheme.accent)
                            Text(L.t("equalizer_balance_right")).font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.onSurfaceVariant)
                        }
                        .disabled(!eq.enabled)
                        .opacity(eq.enabled ? 1 : 0.5)

                        Button { eq.reset() } label: {
                            Text(L.t("equalizer_reset")).foregroundStyle(AppTheme.accent)
                        }.padding(.top, 4)

                        Text(L.t("equalizer_footer"))
                            .font(.system(size: 12)).foregroundStyle(AppTheme.onSurfaceVariant)
                    }
                    .padding(16).padding(.bottom, 80)
                }
            }
            .navigationTitle(L.t("equalizer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L.t("done")) { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func bandLabel(_ i: Int) -> String {
        let f = PlayerEqualizer.frequencies[i]
        return f >= 1000 ? "\(Int(f / 1000))k" : "\(Int(f))"
    }
}
