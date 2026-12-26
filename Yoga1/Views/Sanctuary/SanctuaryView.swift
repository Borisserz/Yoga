import Foundation
internal import SwiftUI

/// Gallery-grade Living 3D Sanctuary: interactive animated 272pt floating island with GPU wind/water/light shaders,
/// tap-to-nurture growth ripples, live 1→6 Evolution Timelapse animation, 6-stage strip, and 3D Trophy Vault.
struct SanctuaryView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedStage: SanctuaryStage?
    @State private var previewIsDark: Bool?
    @State private var lockedStageToast: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var evolutionTask: Task<Void, Never>?
    @State private var isPlayingEvolution = false
    @State private var nurtureCount = 0
    @State private var isVisible = false
    @State private var showAudioMixer = false

    private var currentStage: SanctuaryStage { SanctuaryStage.stage(forXP: app.totalXP) }
    private var displayedStage: SanctuaryStage { selectedStage ?? currentStage }
    private var paletteOverride: SanctuaryPalette? { previewIsDark.map { $0 ? .night : .day } }
    private var effectivePalette: SanctuaryPalette { paletteOverride ?? themeManager.palette(for: colorScheme) }

    var body: some View {
        let palette = effectivePalette
        ZStack {
            palette.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    dioramaHero(palette: palette)
                    evolutionCard(palette: palette)
                    stageStrip(palette: palette)
                    trophyVaultEntryCard(palette: palette)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            if let lockedStageToast {
                VStack {
                    Spacer()
                    LockedStageBanner(text: lockedStageToast, palette: palette, paletteOverride: paletteOverride)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 20)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle(L("Sanctuary"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    HapticsManager.shared.playLightImpact()
                    showAudioMixer = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .tint(palette.primaryAccent)
                .accessibilityLabel("Sound & Audio Mixer")

                Button {
                    let baseIsDark = themeManager.palette(for: colorScheme).isDark
                    let nextIsDark = !palette.isDark
                    withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                        previewIsDark = (nextIsDark == baseIsDark) ? nil : nextIsDark
                    }
                    HapticsManager.shared.playLightImpact()
                } label: {
                    Image(systemName: palette.isDark ? "moon.stars.fill" : "sun.max.fill")
                        .contentTransition(.symbolEffect(.replace))
                }
                .tint(palette.primaryAccent)
                .accessibilityLabel(L(palette.isDark ? "theme.mode.night" : "theme.mode.day"))
            }
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .onAppear { isVisible = true }
        .onDisappear {
            isVisible = false
            stopEvolutionTimelapse()
            toastTask?.cancel()
            toastTask = nil
        }
    }
}

private extension SanctuaryView {
    func showLockedToast(for stage: SanctuaryStage) {
        let needed = max(1, stage.minimumXP - app.totalXP)
        let message = L("%lld XP needed", needed)
        toastTask?.cancel()
        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
            lockedStageToast = message
        }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                    lockedStageToast = nil
                }
            }
        }
    }

    func toggleEvolutionTimelapse() {
        if isPlayingEvolution {
            stopEvolutionTimelapse()
            HapticsManager.shared.playLightImpact()
            return
        }

        isPlayingEvolution = true
        HapticsManager.shared.playLightImpact()
        evolutionTask?.cancel()
        evolutionTask = Task { @MainActor in
            let all = SanctuaryStage.allCases
            for stage in all {
                guard !Task.isCancelled else { break }
                withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                    selectedStage = stage
                }
                nurtureCount += 1
                HapticsManager.shared.playSelection()
                try? await Task.sleep(for: .seconds(1.55))
            }
            guard !Task.isCancelled else { return }
            HapticsManager.shared.playSuccess()
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled else { return }
            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                selectedStage = nil
                isPlayingEvolution = false
            }
        }
    }

    func stopEvolutionTimelapse() {
        evolutionTask?.cancel()
        evolutionTask = nil
        if isPlayingEvolution {
            isPlayingEvolution = false
            selectedStage = nil
        }
    }

    func dioramaHero(palette: SanctuaryPalette) -> some View {
        let stage = displayedStage
        let atmosphere = SanctuaryTimeAtmosphere.current(isDark: palette.isDark)

        return VStack(spacing: 14) {
            HStack(spacing: 8) {
                Text(L("Stage %lld of %lld", stage.rawValue, SanctuaryStage.allCases.count))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(palette.accentSurface, in: Capsule())

                Spacer(minLength: 4)

                if stage != currentStage && !isPlayingEvolution {
                    Button {
                        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                            selectedStage = nil
                        }
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        Label(L("Return to current stage"), systemImage: "arrow.uturn.backward")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.primaryAccent)
                    }
                    .buttonStyle(.plain)
                } else {
                    Label(atmosphere.label, systemImage: atmosphere.icon)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                }
            }

            LivingSanctuaryIslandView(
                stage: stage,
                size: 272,
                cornerRadius: 18,
                palette: palette,
                paletteOverride: paletteOverride,
                interactive: true,
                enableGyro: true,
                showHintPill: true,
                isVisible: isVisible,
                stageProgress: stage == currentStage ? stage.progress(forXP: app.totalXP) : (stage.rawValue < currentStage.rawValue ? 1.0 : 0.72),
                growthTrigger: nurtureCount
            )

            VStack(spacing: 4) {
                Text(stage.title)
                    .font(.title2.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .contentTransition(reduceMotion ? .identity : .opacity)
                Text(stage.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .contentTransition(reduceMotion ? .identity : .opacity)
            }
            .padding(.horizontal, 6)

            // Interactive Nurture & Growth Timelapse pills
            HStack(spacing: 10) {
                Button {
                    nurtureCount += 1
                    HapticsManager.shared.playLightImpact()
                } label: {
                    Label("Water & Grow", systemImage: "drop.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.breathTeal)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(palette.breathTeal.opacity(palette.isDark ? 0.16 : 0.10), in: Capsule())
                }
                .buttonStyle(.tactile)

                Button {
                    toggleEvolutionTimelapse()
                } label: {
                    Label(
                        isPlayingEvolution ? "Stop Growth" : "Watch Growth",
                        systemImage: isPlayingEvolution ? "stop.fill" : "sparkles"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isPlayingEvolution ? palette.onPrimaryAccent : palette.primaryAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(isPlayingEvolution ? palette.primaryAccent : palette.accentSurface, in: Capsule())
                }
                .buttonStyle(.tactile)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero, paletteOverride: paletteOverride)
    }

    func evolutionCard(palette: SanctuaryPalette) -> some View {
        let ratio = isPlayingEvolution
            ? Double(displayedStage.rawValue) / Double(SanctuaryStage.allCases.count)
            : currentStage.progress(forXP: app.totalXP)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("Sanctuary Evolution"))
                    .font(.headline)
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Text(isPlayingEvolution ? L("%lld XP", displayedStage.minimumXP) : L("%lld XP", app.totalXP))
                    .font(SanctuaryFont.roundedMetric(18))
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: displayedStage)
            }

            SanctuaryProgressBar(
                progress: ratio,
                tint: palette.primaryAccent,
                trackColor: palette.subtleFill,
                height: 7
            )

            if isPlayingEvolution {
                Text("Previewing all 6 Sanctuary growth stages")
                    .font(.footnote)
                    .foregroundStyle(palette.primaryAccent)
            } else if let next = currentStage.nextStage {
                Text(L("%lld XP to %@", max(0, next.minimumXP - app.totalXP), next.title))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            } else {
                Text(L("Max stage reached"))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, paletteOverride: paletteOverride)
    }

    func stageStrip(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Stages"))
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 2)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(SanctuaryStage.allCases) { stage in
                        stageCard(stage: stage, palette: palette)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    func stageCard(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let isUnlocked = app.totalXP >= stage.minimumXP
        let isSelected = displayedStage == stage

        return Button {
            stopEvolutionTimelapse()
            if isUnlocked {
                withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                    selectedStage = (stage == currentStage) ? nil : stage
                }
            } else {
                showLockedToast(for: stage)
            }
            HapticsManager.shared.playSelection()
        } label: {
            VStack(spacing: 8) {
                if BundledAssetRegistry.hasImage(named: stage.assetName) {
                    SanctuaryArtworkPortal(
                        assetName: stage.assetName,
                        size: 60,
                        shape: .rounded(12),
                        saturation: (isUnlocked || isSelected) ? 1.0 : 0.0,
                        opacity: (isUnlocked || isSelected) ? 1.0 : 0.45,
                        borderWidth: 0.75,
                        paletteOverride: paletteOverride
                    )
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(palette.primaryAccent, lineWidth: 2)
                        }
                    }
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isUnlocked ? palette.accentSurface : palette.subtleFill)
                            .frame(width: 60, height: 60)
                        Image(systemName: isUnlocked ? stage.symbolName : "lock.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isUnlocked ? palette.primaryAccent : palette.textSecondary)
                    }
                }

                Text(stage.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle((isUnlocked || isSelected) ? palette.textPrimary : palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)

                Text(stage == currentStage ? L("Current") : L("%lld XP", stage.minimumXP))
                    .font(.system(.caption2, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(stage == currentStage ? palette.primaryAccent : palette.textSecondary)
            }
            .frame(width: 108)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card, paletteOverride: paletteOverride)
            .opacity((isUnlocked || isSelected) ? 1.0 : 0.72)
        }
        .buttonStyle(.plain)
    }

    func trophyVaultEntryCard(palette: SanctuaryPalette) -> some View {
        NavigationLink {
            TrophyVaultView()
        } label: {
            HStack(spacing: 14) {
                if BundledAssetRegistry.hasImage(named: "achievement_streak_7") {
                    SanctuaryArtworkPortal(
                        assetName: "achievement_streak_7",
                        size: 46,
                        shape: .circle,
                        borderWidth: 0.75,
                        paletteOverride: paletteOverride
                    )
                } else {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(palette.accentGold)
                        .frame(width: 46, height: 46)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Trophy Vault"))
                        .font(.headline)
                        .foregroundStyle(palette.textPrimary)
                    Text(L("%lld of %lld unlocked", app.earnedAchievements.count, AchievementDefinition.allAchievements.count))
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
            }
            .padding(14)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card, paletteOverride: paletteOverride)
        }
        .buttonStyle(.plain)
    }
}

private struct LockedStageBanner: View {
    let text: String
    let palette: SanctuaryPalette
    let paletteOverride: SanctuaryPalette?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.streakFlame)
            Text(text)
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .sanctuaryGlass(cornerRadius: 20, interactive: false, paletteOverride: paletteOverride)
    }
}
