internal import SwiftUI

/// Tactile 3D Intention Stone check-in: turn the stone with drag gestures or tap pills
/// with crisp Taptic Engine feedback to tune today's yoga practice.
struct MoodCheckInView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedIndex: Int = 0
    @State private var dragRotation: Double = 0

    struct MoodOption: Identifiable {
        var id: String { key }
        let key: String
        let systemImage: String
        let artworkAsset: String
        let subtitle: String

        func color(in palette: SanctuaryPalette) -> Color {
            switch key {
            case "mood.calm": return palette.primaryAccent
            case "mood.energized": return palette.streakFlame
            case "mood.focused": return palette.calmIndigo
            case "mood.relaxed": return palette.breathTeal
            case "mood.tired": return palette.textSecondary
            default: return palette.accentGold
            }
        }
    }

    private let moodOptions = [
        MoodOption(key: "mood.calm", systemImage: "figure.mind.and.body", artworkAsset: "breath_box", subtitle: "Balanced flow & steady breath"),
        MoodOption(key: "mood.energized", systemImage: "bolt.fill", artworkAsset: "med_cat_morning", subtitle: "Dynamic mobility & strength"),
        MoodOption(key: "mood.focused", systemImage: "target", artworkAsset: "med_cat_focus", subtitle: "Mindful alignment & balance"),
        MoodOption(key: "mood.relaxed", systemImage: "leaf.fill", artworkAsset: "med_cat_sleep", subtitle: "Soft unwinding & deep release"),
        MoodOption(key: "mood.tired", systemImage: "moon.zzz.fill", artworkAsset: "med_cat_stress", subtitle: "Gentle restorative recovery"),
        MoodOption(key: "mood.happy", systemImage: "sun.max.fill", artworkAsset: "med_cat_gratitude", subtitle: "Uplifting open-hearted flow")
    ]

    private var activeOption: MoodOption {
        moodOptions[min(max(selectedIndex, 0), moodOptions.count - 1)]
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let option = activeOption
        let accent = option.color(in: palette)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    Text("Turn the stone or choose your state to tune today's practice")
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)

                    intentionStoneHero(option: option, accent: accent, palette: palette)

                    moodSelectionGrid(palette: palette)

                    Button {
                        app.updateMoodKey(option.key)
                        HapticsManager.shared.playSuccess()
                        dismiss()
                    } label: {
                        Text("Apply Intention")
                            .font(.headline)
                            .foregroundStyle(palette.onPrimaryAccent)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(palette.primaryAccent, in: Capsule())
                    }
                    .buttonStyle(.tactile)
                    .padding(.top, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("How do you feel?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        app.updateMoodKey(activeOption.key)
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)
                }
            }
            .onAppear {
                if let idx = moodOptions.firstIndex(where: { $0.key == app.moodKey }) {
                    selectedIndex = idx
                }
            }
        }
    }

    private func intentionStoneHero(option: MoodOption, accent: Color, palette: SanctuaryPalette) -> some View {
        VStack(spacing: 14) {
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(Color.black.opacity(palette.isDark ? 0.50 : 0.16))
                    .frame(width: 112, height: 14)
                    .blur(radius: 8)
                    .offset(y: 6)

                Group {
                    if BundledAssetRegistry.hasImage(named: option.artworkAsset) {
                        SanctuaryArtworkPortal(
                            assetName: option.artworkAsset,
                            size: 156,
                            shape: .circle,
                            borderWidth: 1.0
                        )
                    } else {
                        ZStack {
                            Circle()
                                .fill(accent.opacity(palette.isDark ? 0.20 : 0.12))
                                .frame(width: 156, height: 156)
                            Image(systemName: option.systemImage)
                                .font(.system(size: 48, weight: .medium))
                                .foregroundStyle(accent)
                        }
                    }
                }
                .id(option.key)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
                .rotation3DEffect(
                    .degrees(reduceMotion ? 0 : dragRotation),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.5
                )
                .card3DTilt(maxTilt: 6, cornerRadius: 78, specularGlare: false, enableGyro: true)
            }
            .frame(height: 170)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        dragRotation = min(max(Double(value.translation.width) * 0.18, -28), 28)
                    }
                    .onEnded { value in
                        let step = value.translation.width < -32 ? 1 : (value.translation.width > 32 ? -1 : 0)
                        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                            dragRotation = 0
                            if step != 0 {
                                selectedIndex = (selectedIndex + step + moodOptions.count) % moodOptions.count
                                app.updateMoodKey(activeOption.key)
                            }
                        }
                        if step != 0 {
                            HapticsManager.shared.playSelection()
                        }
                    }
            )

            VStack(spacing: 4) {
                Text(L(option.key))
                    .font(.title2.bold())
                    .foregroundStyle(palette.textPrimary)
                Text(option.subtitle)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }

    private func moodSelectionGrid(palette: SanctuaryPalette) -> some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ],
            spacing: 10
        ) {
            ForEach(Array(moodOptions.enumerated()), id: \.element.id) { index, option in
                let isSelected = (index == selectedIndex)
                let accent = option.color(in: palette)

                Button {
                    withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                        selectedIndex = index
                        app.updateMoodKey(option.key)
                    }
                    HapticsManager.shared.playSelection()
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: option.systemImage)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isSelected ? accent : palette.textSecondary)
                            .symbolRenderingMode(.hierarchical)
                            .accessibilityHidden(true)

                        Text(L(option.key))
                            .font(.caption.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? accent : palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        isSelected ? accent.opacity(palette.isDark ? 0.16 : 0.10) : palette.surface,
                        in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                            .strokeBorder(isSelected ? accent : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(L(option.key))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }
}

#Preview {
    MoodCheckInView()
        .environment(AppState())
        .environment(ThemeManager.shared)
}
