internal import SwiftUI

/// Native Apple-style Meditation Library elevated with bundled 3D travertine & moonstone sculptures.
struct MeditationLibraryView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var category: MeditationCategory?

    init() {}

    private var items: [Meditation] { MeditationLibrary.meditations(in: category) }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                NavigationLink {
                    MeditationDetailView(meditation: MeditationLibrary.featured)
                } label: {
                    FeaturedMeditationCard(meditation: MeditationLibrary.featured, palette: palette)
                }
                .buttonStyle(.tactile)

                MeditationCategoryRow(selection: $category, palette: palette)

                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, meditation in
                        NavigationLink {
                            MeditationDetailView(meditation: meditation)
                        } label: {
                            MeditationRowCard(meditation: meditation, palette: palette)
                        }
                        .buttonStyle(.plain)

                        if index < items.count - 1 {
                            Divider()
                                .overlay(palette.border)
                                .padding(.leading, 82)
                        }
                    }
                }
                .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Meditation")
        .navigationBarTitleDisplayMode(.large)
    }
}

private struct MeditationCategoryRow: View {
    @Binding var selection: MeditationCategory?
    let palette: SanctuaryPalette

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                MeditationCategoryChip(
                    title: L("med.cat.all"),
                    icon: "square.grid.2x2",
                    active: selection == nil,
                    palette: palette
                ) { selection = nil }

                ForEach(MeditationCategory.allCases) { cat in
                    MeditationCategoryChip(
                        title: cat.title,
                        icon: cat.icon,
                        active: selection == cat,
                        palette: palette
                    ) { selection = (selection == cat) ? nil : cat }
                }
            }
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct MeditationCategoryChip: View {
    let title: String
    let icon: String
    let active: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.footnote.weight(.medium))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(active ? palette.primaryAccent : palette.surface, in: Capsule())
            .foregroundStyle(active ? palette.onPrimaryAccent : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}

private struct FeaturedMeditationCard: View {
    let meditation: Meditation
    let palette: SanctuaryPalette

    var body: some View {
        let assetName = "med_cat_\(meditation.category.rawValue)"

        HStack(spacing: 14) {
            if BundledAssetRegistry.hasImage(named: assetName) {
                SanctuaryArtworkPortal(
                    assetName: assetName,
                    size: 96,
                    shape: .rounded(14),
                    borderWidth: 0.75
                )
            } else {
                Image(systemName: meditation.category.icon)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(palette.calmIndigo)
                    .frame(width: 96, height: 96)
                    .background(
                        palette.calmIndigo.opacity(palette.isDark ? 0.18 : 0.10),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(L("Today's pick"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.calmIndigo)

                Text(meditation.title)
                    .font(.title3.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.leading)

                Text(meditation.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 12) {
                    Label(L("%lld min", meditation.displayMinutes), systemImage: "clock")
                    Label(meditation.guided ? L("Guided") : L("Timer"), systemImage: meditation.guided ? "waveform" : "timer")
                }
                .font(.system(.caption, design: .rounded).weight(.medium).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
                .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }
}

private struct MeditationRowCard: View {
    let meditation: Meditation
    let palette: SanctuaryPalette

    var body: some View {
        let assetName = "med_cat_\(meditation.category.rawValue)"

        HStack(spacing: 14) {
            if BundledAssetRegistry.hasImage(named: assetName) {
                SanctuaryArtworkPortal(
                    assetName: assetName,
                    size: 54,
                    shape: .rounded(12),
                    borderWidth: 0.75
                )
            } else {
                Image(systemName: meditation.category.icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(palette.calmIndigo)
                    .frame(width: 54, height: 54)
                    .background(
                        palette.calmIndigo.opacity(palette.isDark ? 0.18 : 0.10),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(meditation.title)
                    .font(.headline)
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Text(meditation.subtitle)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(L("%lld min", meditation.displayMinutes))
                    .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                Image(systemName: meditation.guided ? "waveform" : "timer")
                    .font(.caption)
                    .foregroundStyle(palette.textTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 74)
        .contentShape(Rectangle())
    }
}

struct MeditationDetailView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let meditation: Meditation
    @State private var selectedMinutes: Int
    @State private var showPlayer = false

    init(meditation: Meditation) {
        self.meditation = meditation
        _selectedMinutes = State(initialValue: meditation.guided ? meditation.guidedMinutes : (meditation.durationOptions.first ?? 10))
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let assetName = "med_cat_\(meditation.category.rawValue)"

        ScrollView {
            VStack(spacing: 24) {
                if BundledAssetRegistry.hasImage(named: assetName) {
                    SanctuaryArtworkPortal(
                        assetName: assetName,
                        size: 148,
                        shape: .circle,
                        borderWidth: 0.75
                    )
                    .card3DTilt(maxTilt: 5, cornerRadius: 74, specularGlare: false, enableGyro: true)
                    .padding(.top, 12)
                } else {
                    Image(systemName: meditation.category.icon)
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(palette.calmIndigo)
                        .frame(width: 108, height: 108)
                        .background(
                            palette.calmIndigo.opacity(palette.isDark ? 0.18 : 0.10),
                            in: Circle()
                        )
                        .padding(.top, 12)
                }

                VStack(spacing: 8) {
                    Text(meditation.title)
                        .font(.title.bold())
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(meditation.subtitle)
                        .font(.body)
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }

                detailsCard(palette: palette)

                if !meditation.guided {
                    durationPicker(palette: palette)
                }

                beginButton(palette: palette)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Session Info")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showPlayer) {
            MeditationPlayerView(meditation: meditation, minutes: selectedMinutes)
        }
    }

    private func detailsCard(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 0) {
            LabeledContent("Meditation Style") {
                Label(meditation.guided ? "Guided Flow" : "Silent Timer", systemImage: meditation.guided ? "waveform" : "timer")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(16)

            Divider().overlay(palette.border).padding(.leading, 16)

            LabeledContent("Category") {
                Text(meditation.category.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.calmIndigo)
            }
            .padding(16)

            if meditation.guided {
                Divider().overlay(palette.border).padding(.leading, 16)

                LabeledContent("Stages") {
                    Text("\(meditation.segments.count) Steps")
                        .font(.system(.subheadline, design: .rounded).weight(.medium).monospacedDigit())
                        .foregroundStyle(palette.textPrimary)
                }
                .padding(16)

                Divider().overlay(palette.border).padding(.leading, 16)

                LabeledContent("XP Reward") {
                    Text("+\(meditation.displayMinutes * AppState.xpPerMinute) XP")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(palette.primaryAccent)
                }
                .padding(16)
            }
        }
        .font(.subheadline)
        .foregroundStyle(palette.textSecondary)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func durationPicker(palette: SanctuaryPalette) -> some View {
        let chipAnim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Choose session duration")
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 2)

            HStack(spacing: 10) {
                ForEach(meditation.durationOptions, id: \.self) { mins in
                    let isActive = (selectedMinutes == mins)
                    Button {
                        withAnimation(chipAnim) { selectedMinutes = mins }
                        HapticsManager.shared.playSelection()
                    } label: {
                        Text(L("%lld min", mins))
                            .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(isActive ? palette.primaryAccent : palette.surface, in: Capsule())
                            .foregroundStyle(isActive ? palette.onPrimaryAccent : palette.textPrimary)
                    }
                    .buttonStyle(.tactile)
                }
            }
        }
    }

    private func beginButton(palette: SanctuaryPalette) -> some View {
        Button {
            HapticsManager.shared.playLightImpact()
            showPlayer = true
        } label: {
            Label("Begin Meditation", systemImage: "play.fill")
                .font(.headline)
                .foregroundStyle(palette.onPrimaryAccent)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(palette.primaryAccent, in: Capsule())
        }
        .buttonStyle(.tactile)
        .padding(.top, 4)
    }
}
