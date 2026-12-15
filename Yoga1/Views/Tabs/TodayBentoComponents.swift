import Foundation
internal import SwiftUI
import SwiftData

// MARK: - Saved Flows Quick Resume Row

/// Horizontal quick-resume strip of user-created custom flows on `TodayView`.
struct SavedFlowsQuickResumeRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let flows: [CustomFlowModel]
    let onLaunch: (CustomFlowModel) -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Text("Your Saved Flows")
                .font(SanctuaryFont.roundedTitle(15))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(flows, id: \.flowId) { flow in
                        SavedFlowQuickResumeCard(flow: flow, palette: palette) {
                            onLaunch(flow)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

private struct SavedFlowQuickResumeCard: View {
    let flow: CustomFlowModel
    let palette: SanctuaryPalette
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(palette.primaryAccent.opacity(0.16))
                        .frame(width: 36, height: 36)
                    Image(systemName: "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.primaryAccent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(flow.title)
                            .font(SanctuaryFont.roundedTitle(14))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        if flow.isAIGenerated {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(palette.secondaryAccent)
                        }
                    }
                    HStack(spacing: 5) {
                        Text(L("%lld min", flow.totalMinutes))
                        Text("•")
                        Text(L("%lld poses", flow.poseKeys.count))
                    }
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .sanctuaryGlass(cornerRadius: 18, tint: palette.primaryAccent.opacity(palette.isDark ? 0.12 : 0.08))
        }
        .buttonStyle(.tactile)
        .accessibilityIdentifier("today.savedFlow.\(flow.flowId.uuidString)")
    }
}

// MARK: - Floating Sanctuary Preview Card

/// Compact floating 3D Living Sanctuary preview card linking directly into `SanctuaryView`.
struct SanctuaryPreviewCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let totalXP: Int
    @State private var isFloating = false

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let stage = SanctuaryStage.stage(forXP: totalXP)
        let stageTint = (stage.fallbackColors.first ?? palette.primaryAccent).opacity(0.14)

        NavigationLink(value: TodayRoute.sanctuary) {
            HStack(spacing: 16) {
                dioramaPreview(stage: stage, palette: palette)
                stageDetails(stage: stage, palette: palette)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryGlass(cornerRadius: 24, tint: stageTint)
            .card3DTilt(maxTilt: 8, cornerRadius: 24, specularGlare: true)
        }
        .buttonStyle(.plain)
        .onAppear {
            guard !reduceMotion, !isFloating else { return }
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) { isFloating = true }
        }
    }

    private func dioramaPreview(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let glowColors = [
            (stage.fallbackColors.first ?? palette.primaryAccent).opacity(0.30),
            (stage.fallbackColors.last ?? palette.secondaryAccent).opacity(0.10),
            .clear
        ]
        return ZStack {
            Circle().fill(RadialGradient(colors: glowColors, center: .center, startRadius: 8, endRadius: 56)).frame(width: 96, height: 96)
            Ellipse().fill(Color.black.opacity(palette.isDark ? 0.36 : 0.14))
                .frame(width: 64, height: 12).blur(radius: 5).offset(y: 38)
            dioramaImage(stage: stage, palette: palette).frame(width: 84, height: 84)
                .offset(y: isFloating && !reduceMotion ? -4 : 3)
        }
        .frame(width: 96, height: 96)
    }

    @ViewBuilder
    private func dioramaImage(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        if UIImage(named: stage.assetName) != nil {
            SanctuaryArtworkPortal(assetName: stage.assetName, size: 84, shape: .rounded(22), shadowRadius: 8)
        } else {
            let grad = LinearGradient(colors: stage.fallbackColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            ZStack {
                Circle().fill(palette.elevatedSurface.opacity(0.92)).frame(width: 64, height: 64)
                    .overlay(Circle().strokeBorder(grad, lineWidth: 2.5))
                Image(systemName: stage.symbolName).font(.system(size: 26, weight: .semibold)).foregroundStyle(grad)
            }
        }
    }

    private func stageDetails(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let ratio = stage.progress(forXP: totalXP)
        let barGradient = LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .leading, endPoint: .trailing)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L("Stage %lld of %lld", stage.rawValue, SanctuaryStage.allCases.count))
                    .font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.textSecondary)
            }
            Text(stage.title).font(SanctuaryFont.serifTitle(20)).foregroundStyle(palette.textPrimary).lineLimit(1)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border)
                    Capsule().fill(barGradient).frame(width: max(8, geo.size.width * ratio))
                }
            }.frame(height: 7)
            HStack {
                Text(L("%lld XP", totalXP))
                    .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy, value: totalXP)
                Spacer()
                if let next = stage.nextStage {
                    Text(L("%lld XP to %@", max(0, next.minimumXP - totalXP), next.title))
                        .font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textSecondary).lineLimit(1)
                } else {
                    Text("Max stage reached").font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.secondaryAccent)
                }
            }
        }
    }
}

// MARK: - Bento Quick Actions

/// Quick-launch Bento grid for Meditation, Breath Coach, Quests, and the 3D Trophy Vault.
struct BentoQuickActionsRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let earnedAchievementsCount: Int
    let totalAchievementsCount: Int

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink { MeditationLibraryView() } label: {
                BentoQuickActionCard(
                    title: "Meditate",
                    description: String(localized: "Find calm and clarity with mindful practices"),
                    systemImage: "moon.stars.fill", assetName: "med_cat_stress", accentColor: .indigo, palette: palette
                )
            }
            NavigationLink { BreathCoachView() } label: {
                BentoQuickActionCard(
                    title: "Breathing",
                    description: String(localized: "Relieve stress and increase immediate focus"),
                    systemImage: "wind", assetName: "breath_box", accentColor: palette.primaryAccent, palette: palette
                )
            }
            NavigationLink { ChallengeArenaView() } label: {
                BentoQuickActionCard(
                    title: "Quests",
                    description: String(localized: "Join active goals and collect achievements"),
                    systemImage: "flame.fill", assetName: "quest_1", accentColor: palette.secondaryAccent, palette: palette
                )
            }
            NavigationLink { TrophyVaultView() } label: {
                BentoQuickActionCard(
                    title: "Trophy Vault",
                    description: L("%lld of %lld unlocked", earnedAchievementsCount, totalAchievementsCount),
                    systemImage: "trophy.fill", assetName: "achievement_first_step", accentColor: palette.secondaryAccent, palette: palette
                )
            }
        }
        .buttonStyle(.tactile)
    }
}

private struct BentoQuickActionCard: View {
    let title: LocalizedStringKey
    let description: String
    let systemImage: String
    let assetName: String
    let accentColor: Color
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                iconBadge
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(palette.textSecondary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.85)
                Text(description).font(SanctuaryFont.roundedBody(12)).foregroundStyle(palette.textSecondary)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .sanctuaryGlass(cornerRadius: 22, tint: accentColor.opacity(palette.isDark ? 0.14 : 0.10))
    }

    @ViewBuilder
    private var iconBadge: some View {
        if UIImage(named: assetName) != nil {
            SanctuaryArtworkPortal(assetName: assetName, size: 40, shape: .rounded(14), borderWidth: 1.0, shadowRadius: 4)
        } else {
            ZStack {
                Circle().fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.28), palette.primaryAccent.opacity(0.14)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                ).frame(width: 40, height: 40)
                Image(systemName: systemImage).font(.system(size: 17, weight: .bold)).foregroundStyle(accentColor)
            }
            .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
        }
    }
}

// MARK: - 3D Intensity Selector

/// Selector to tune today's adaptive practice intensity (Auto, Restore, Balanced, Energize).
struct IntensitySelector3D: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: PracticeIntensity?

    private let options: [PracticeIntensity?] = [nil, .restore, .balanced, .energize]

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Text("Tune today's energy").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { opt in intensityChip(for: opt, palette: palette) }
            }
        }
    }

    private func intensityChip(for opt: PracticeIntensity?, palette: SanctuaryPalette) -> some View {
        let isActive = (selection == opt)
        let accent = accentColor(for: opt, palette: palette)
        let activeForeground: Color = (opt == .energize) ? .white : (palette.isDark ? .black : .white)
        let activeGradient = LinearGradient(colors: [accent, accent.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing)

        return Button {
            let anim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75)
            withAnimation(anim) { selection = opt }
            HapticsManager.shared.playLightImpact()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: opt?.icon ?? "wand.and.stars")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isActive ? activeForeground : accent)
                Text(opt?.title ?? L("intensity.auto"))
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(isActive ? activeForeground : palette.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(
                    isActive ? AnyShapeStyle(activeGradient) : AnyShapeStyle(palette.elevatedSurface.opacity(palette.isDark ? 0.55 : 0.72))
                )
            )
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(isActive ? Color.clear : palette.border, lineWidth: 1))
            .shadow(color: isActive ? accent.opacity(0.32) : .clear, radius: 10, y: 4)
            .scaleEffect(isActive ? 1.03 : 1.0)
        }
        .buttonStyle(.tactile)
    }

    private func accentColor(for intensity: PracticeIntensity?, palette: SanctuaryPalette) -> Color {
        switch intensity {
        case .none, .restore: return palette.primaryAccent
        case .balanced: return palette.secondaryAccent
        case .energize: return .indigo
        }
    }
}

// MARK: - 3D Concentric Progress Hub

/// Dual concentric rings displaying Weekly Goal completion and Yoga Level XP progress.
struct ProgressHub3D: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let weeklyDone: Int, weeklyTarget: Int
    let weeklyProgress: Double
    let level: Int, xpProgress: Double, xpInto: Int, xpNext: Int

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        HStack(spacing: 20) {
            concentricRings(palette: palette)
            metricsColumn(palette: palette)
            Spacer(minLength: 0)
        }
        .padding(18).sanctuaryGlass(cornerRadius: 24)
    }

    private func concentricRings(palette: SanctuaryPalette) -> some View {
        let outerTrim = CGFloat(max(0.02, min(weeklyProgress, 1.0)))
        let innerTrim = CGFloat(max(0.02, min(xpProgress, 1.0)))

        return ZStack {
            Circle().stroke(palette.border, lineWidth: 10).frame(width: 90, height: 90)
            Circle().stroke(palette.border, lineWidth: 10).frame(width: 66, height: 66)
            Circle().trim(from: 0, to: outerTrim)
                .stroke(
                    LinearGradient(colors: [palette.primaryAccent, palette.primaryAccent.opacity(0.65)], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .frame(width: 90, height: 90).rotationEffect(.degrees(-90))
                .shadow(color: palette.primaryAccent.opacity(0.28), radius: 5)
            Circle().trim(from: 0, to: innerTrim)
                .stroke(
                    LinearGradient(colors: [palette.secondaryAccent, palette.primaryAccent], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .frame(width: 66, height: 66).rotationEffect(.degrees(-90))
                .shadow(color: palette.secondaryAccent.opacity(0.28), radius: 5)
            Image(systemName: "sparkles").font(.system(size: 16, weight: .semibold)).foregroundStyle(palette.primaryAccent)
        }
        .frame(width: 100, height: 100)
        .accessibilityHidden(true)
    }

    private func metricsColumn(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Weekly Goal").font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textSecondary)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(weeklyDone)").font(SanctuaryFont.roundedMetric(20)).foregroundStyle(palette.primaryAccent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy, value: weeklyDone)
                    Text(L("/ %lld days", weeklyTarget)).font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textSecondary)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Yoga Level %lld", level)).font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textSecondary)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy, value: level)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(xpInto)").font(SanctuaryFont.roundedMetric(16)).foregroundStyle(palette.secondaryAccent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy, value: xpInto)
                    Text("/ \(L("%lld XP", xpNext))").font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textSecondary)
                }
            }
        }
    }
}

// MARK: - Bento Stats Card

/// Row of three quick-tap stats pills for Minutes, Streak, and Mood.
struct BentoStatsCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let minutes: Int, streak: Int
    let mood: String
    let onTapMinutes: () -> Void, onTapStreak: () -> Void, onTapMood: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        HStack(spacing: 12) {
            Button(action: onTapMinutes) {
                BentoStatPill(title: "Minutes", value: "\(minutes)", icon: "clock.fill", color: palette.primaryAccent, palette: palette, isNumeric: true)
            }
            Button(action: onTapStreak) {
                BentoStatPill(
                    title: "Streak", value: "\(streak)", icon: "flame.fill",
                    color: palette.secondaryAccent, palette: palette, isNumeric: true, bounceTrigger: streak
                )
            }
            Button(action: onTapMood) {
                BentoStatPill(title: "Mood", value: mood, icon: "heart.fill", color: .pink, palette: palette, isNumeric: false)
            }
        }
        .buttonStyle(.tactile).frame(maxWidth: .infinity)
    }
}

private struct BentoStatPill: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: LocalizedStringKey
    let value: String
    let icon: String
    let color: Color
    let palette: SanctuaryPalette
    let isNumeric: Bool
    var bounceTrigger: Int?

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(color.opacity(0.16)).frame(width: 36, height: 36)
                Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundStyle(color).sanctuarySymbolBounce(value: bounceTrigger)
            }
            Text(value).font(SanctuaryFont.roundedMetric(18)).foregroundStyle(palette.textPrimary).lineLimit(1).minimumScaleFactor(0.75)
                .contentTransition(reduceMotion ? .identity : (isNumeric ? .numericText() : .opacity))
                .animation(reduceMotion ? nil : .snappy, value: value)
            Text(title).font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14).padding(.horizontal, 6).sanctuaryGlass(cornerRadius: 20)
    }
}
