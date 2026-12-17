import Foundation
internal import SwiftUI

/// Floating 3D Living Sanctuary view with stage evolution, ambiance preview, and Trophy Vault entry.
struct SanctuaryView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedStage: SanctuaryStage?
    @State private var previewIsDark: Bool?
    @State private var floatStart = Date()
    @State private var rippleOrigin: CGPoint = .zero
    @State private var rippleTriggerDate: Date?
    @State private var lockedStageToast: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var isVisible = false

    private var currentStage: SanctuaryStage { SanctuaryStage.stage(forXP: app.totalXP) }
    private var displayedStage: SanctuaryStage { selectedStage ?? currentStage }
    private var paletteOverride: SanctuaryPalette? { previewIsDark.map { $0 ? .night : .day } }
    private var effectivePalette: SanctuaryPalette { paletteOverride ?? themeManager.palette(for: colorScheme) }

    var body: some View {
        let palette = effectivePalette
        ZStack {
            SanctuaryBackdropView(animate: false, paletteOverride: paletteOverride)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    dioramaHero(palette: palette)
                    evolutionCard(palette: palette)
                    stageStrip(palette: palette)
                    trophyVaultEntryCard(palette: palette)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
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
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            isVisible = true
        }
        .onDisappear {
            isVisible = false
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
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.8)) {
            lockedStageToast = message
        }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                    lockedStageToast = nil
                }
            }
        }
    }

    func dioramaHero(palette: SanctuaryPalette) -> some View {
        let stage = displayedStage
        let tint = (stage.fallbackColors.first ?? palette.primaryAccent).opacity(0.14)
        return VStack(spacing: 12) {
            dioramaHeader(stage: stage, palette: palette)
            dioramaArtworkCanvas(stage: stage, palette: palette)
            VStack(spacing: 4) {
                Text(stage.title).font(SanctuaryFont.serifDisplay(28)).foregroundStyle(palette.textPrimary).multilineTextAlignment(.center)
                Text(stage.subtitle).font(SanctuaryFont.serifSubtitle(15)).foregroundStyle(palette.textSecondary).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 8)
        }
        .padding(18)
        .sanctuaryGlass(cornerRadius: SanctuaryRadius.hero, tint: tint, paletteOverride: paletteOverride)
        .overlay {
            SanctuaryParticleCanvas(isDarkOverride: previewIsDark)
                .clipShape(RoundedRectangle(cornerRadius: SanctuaryRadius.hero, style: .continuous))
        }
        .card3DTilt(maxTilt: 8, cornerRadius: SanctuaryRadius.hero, specularGlare: true)
    }

    func dioramaHeader(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 8) {
            Text(L("Stage %lld of %lld", stage.rawValue, SanctuaryStage.allCases.count))
                .font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.primaryAccent)
                .lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(palette.primaryAccent.opacity(0.14), in: Capsule())

            if stage != currentStage {
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8)) { selectedStage = nil }
                    HapticsManager.shared.playLightImpact()
                } label: {
                    Label(L("Return to current stage"), systemImage: "arrow.uturn.backward")
                        .font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textSecondary)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(palette.elevatedSurface.opacity(0.8), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 4)
            Button {
                let baseIsDark = themeManager.palette(for: colorScheme).isDark
                let nextIsDark = !palette.isDark
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                    previewIsDark = (nextIsDark == baseIsDark) ? nil : nextIsDark
                }
                HapticsManager.shared.playLightImpact()
            } label: {
                Label(L(palette.isDark ? "theme.mode.night" : "theme.mode.day"), systemImage: palette.isDark ? "moon.stars.fill" : "sun.max.fill")
                    .font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .contentTransition(.symbolEffect(.replace))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(palette.elevatedSurface.opacity(0.85), in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    func dioramaArtworkCanvas(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let hasAsset = BundledAssetRegistry.hasImage(named: stage.assetName)
        let isAnimating = isVisible && !reduceMotion && scenePhase == .active
        let portalShape = RoundedRectangle(cornerRadius: 34, style: .continuous)

        return TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let elapsed = isAnimating ? timeline.date.timeIntervalSince(floatStart) : 0.0
            let touchOrigin = rippleOrigin
            let touchElapsed = rippleTriggerDate.map { max(0.0, timeline.date.timeIntervalSince($0)) } ?? 10.0
            let rippleAmplitude: Float = isAnimating ? 2.0 : 0.0
            let touchStrength: Float = (isAnimating && touchElapsed < 1.8) ? 5.5 : 0.0
            let floatY = isAnimating ? CGFloat(sin(elapsed * 1.35) * 6.0) : 0.0
            let shadowScale = isAnimating ? (1.0 - (Double(floatY) / 90.0)) : 1.0
            let glow = RadialGradient(
                colors: [
                    (stage.fallbackColors.first ?? palette.primaryAccent).opacity(0.32),
                    (stage.fallbackColors.last ?? palette.secondaryAccent).opacity(0.14),
                    .clear
                ],
                center: .center, startRadius: 12, endRadius: 125
            )
            ZStack {
                Circle().fill(glow).frame(width: 240, height: 240)
                Ellipse()
                    .fill(Color.black.opacity(palette.isDark ? 0.42 : 0.16))
                    .frame(width: 148, height: 26).blur(radius: 10).scaleEffect(x: shadowScale, y: 1.0).offset(y: 94)
                dioramaImage(stage: stage, hasAsset: hasAsset, palette: palette)
                    .frame(width: 210, height: 210)
                    .visualEffect { content, proxy in
                        content.distortionEffect(
                            ShaderLibrary.waterRipple(
                                .float2(proxy.size),
                                .float(Float(elapsed)),
                                .float(rippleAmplitude),
                                .float2(touchOrigin),
                                .float(Float(touchElapsed)),
                                .float(touchStrength)
                            ),
                            maxSampleOffset: CGSize(width: 8, height: 8)
                        )
                    }
                    .clipShape(portalShape)
                    .overlay {
                        if hasAsset {
                            portalShape
                                .fill(
                                    RadialGradient(
                                        colors: [.clear, .clear, Color.black.opacity(palette.isDark ? 0.24 : 0.10)],
                                        center: .center,
                                        startRadius: 56,
                                        endRadius: 108
                                    )
                                )
                                .allowsHitTesting(false)
                            portalShape
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(palette.isDark ? 0.45 : 0.72), palette.border],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                                .allowsHitTesting(false)
                        }
                    }
                    .gesture(
                        SpatialTapGesture(coordinateSpace: .local)
                            .onEnded { value in
                                guard !reduceMotion else { return }
                                rippleOrigin = value.location
                                rippleTriggerDate = .now
                                HapticsManager.shared.playSelection()
                            }
                    )
                    .offset(y: floatY - 6)
            }
            .frame(height: 236)
        }
    }

    @ViewBuilder
    func dioramaImage(stage: SanctuaryStage, hasAsset: Bool, palette: SanctuaryPalette) -> some View {
        if hasAsset {
            SanctuaryArtworkPortal(
                assetName: stage.assetName,
                size: 210,
                shape: .rounded(34),
                borderWidth: 0,
                shadowRadius: 16,
                paletteOverride: paletteOverride
            )
        } else {
            let grad = LinearGradient(colors: stage.fallbackColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            ZStack {
                RoundedRectangle(cornerRadius: 36, style: .continuous).fill(grad).frame(width: 156, height: 156)
                    .rotationEffect(.degrees(45)).scaleEffect(y: 0.62).offset(y: 26)
                    .shadow(color: (stage.fallbackColors.first ?? palette.primaryAccent).opacity(0.35), radius: 14, y: 8)
                Circle().fill(palette.elevatedSurface.opacity(0.92)).frame(width: 96, height: 96)
                    .overlay(Circle().strokeBorder(grad, lineWidth: 3)).offset(y: -14)
                Image(systemName: stage.symbolName).font(.system(size: 40, weight: .semibold)).foregroundStyle(grad).offset(y: -14)
            }
        }
    }

    func evolutionCard(palette: SanctuaryPalette) -> some View {
        let ratio = currentStage.progress(forXP: app.totalXP)
        let barGrad = LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .leading, endPoint: .trailing)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("Sanctuary Evolution")).font(SanctuaryFont.roundedTitle(16)).foregroundStyle(palette.textPrimary)
                Spacer()
                Text(L("%lld XP", app.totalXP))
                    .font(SanctuaryFont.roundedMetric(17))
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy, value: app.totalXP)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border)
                    Capsule()
                        .fill(barGrad)
                        .frame(width: ratio > 0 ? max(8, geo.size.width * ratio) : 0)
                        .animation(reduceMotion ? nil : .spring(response: 0.65, dampingFraction: 0.8), value: ratio)
                }
            }.frame(height: 10)
            if let next = currentStage.nextStage {
                Text(L("%lld XP to %@", max(0, next.minimumXP - app.totalXP), next.title))
                    .font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.textSecondary)
            } else {
                Text(L("Max stage reached")).font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.secondaryAccent)
            }
        }
        .padding(18).sanctuaryCard(cornerRadius: SanctuaryRadius.card, paletteOverride: paletteOverride)
    }

    func stageStrip(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Stages")).font(SanctuaryFont.roundedTitle(16)).foregroundStyle(palette.textPrimary).padding(.horizontal, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(SanctuaryStage.allCases) { stage in stageCard(stage: stage, palette: palette) }
                }.padding(.vertical, 2)
            }
        }
    }

    func stageCard(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let isUnlocked = app.totalXP >= stage.minimumXP
        let isSelected = displayedStage == stage
        let circleColors = isUnlocked ? stage.fallbackColors.map { $0.opacity(0.24) } : [palette.surface, palette.secondaryBackground]
        return Button {
            if isUnlocked {
                withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8)) {
                    selectedStage = (stage == currentStage) ? nil : stage
                }
            } else {
                showLockedToast(for: stage)
            }
            HapticsManager.shared.playLightImpact()
        } label: {
            VStack(spacing: 8) {
                if isUnlocked, BundledAssetRegistry.hasImage(named: stage.assetName) {
                    SanctuaryArtworkPortal(
                        assetName: stage.assetName,
                        size: 48,
                        shape: .circle,
                        borderWidth: isSelected ? 2.0 : 1.0,
                        shadowRadius: 4,
                        paletteOverride: paletteOverride
                    )
                } else {
                    ZStack {
                        Circle().fill(LinearGradient(colors: circleColors, startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 48, height: 48)
                        Image(systemName: isUnlocked ? stage.symbolName : "lock.fill").font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(isUnlocked ? palette.primaryAccent : palette.textSecondary)
                    }
                }
                Text(stage.title).font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)
                    .lineLimit(2).minimumScaleFactor(0.78).multilineTextAlignment(.center)
                Text(stage == currentStage ? L("Current") : L("%lld XP", stage.minimumXP))
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(stage == currentStage ? palette.primaryAccent : palette.textSecondary)
            }
            .frame(width: 120).padding(.vertical, 12).padding(.horizontal, 8)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: isSelected ? palette.primaryAccent.opacity(0.22) : nil, paletteOverride: paletteOverride)
            .overlay(RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous).strokeBorder(isSelected ? palette.primaryAccent : .clear, lineWidth: 1.6))
            .opacity(isUnlocked ? 1.0 : 0.68)
        }
        .buttonStyle(.plain)
    }

    func trophyVaultEntryCard(palette: SanctuaryPalette) -> some View {
        let iconColors = [palette.secondaryAccent.opacity(0.32), palette.primaryAccent.opacity(0.24)]
        return NavigationLink {
            TrophyVaultView()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(LinearGradient(colors: iconColors, startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 54, height: 54)
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(palette.secondaryAccent)
                        .sanctuarySymbolBounce(value: app.earnedAchievements.count)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Trophy Vault")).font(SanctuaryFont.roundedTitle(17)).foregroundStyle(palette.textPrimary)
                    Text(L("Spin 3D medals and inspect your milestones"))
                        .font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.textSecondary)
                        .lineLimit(2).minimumScaleFactor(0.88)
                    Text(L("%lld of %lld unlocked", app.earnedAchievements.count, AchievementDefinition.allAchievements.count))
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.primaryAccent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy, value: app.earnedAchievements.count)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(18).sanctuaryCard(cornerRadius: SanctuaryRadius.card, paletteOverride: paletteOverride)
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
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.secondaryAccent)
            Text(text)
                .font(SanctuaryFont.roundedCaption(13))
                .foregroundStyle(palette.textPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .sanctuaryGlass(cornerRadius: 20, tint: palette.secondaryAccent.opacity(0.16), interactive: true, paletteOverride: paletteOverride)
        .shadow(color: Color.black.opacity(palette.isDark ? 0.3 : 0.12), radius: 10, y: 4)
    }
}
