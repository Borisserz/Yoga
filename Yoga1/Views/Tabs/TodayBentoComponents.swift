import Foundation
internal import SwiftUI

// MARK: - Living 3D Sanctuary Hero Card

/// Floating 3D Living Sanctuary hero card with gentle levitation, contact shadow, and subtle gyro tilt.
struct SanctuaryPreviewCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let totalXP: Int
    var transitionNamespace: Namespace.ID? = nil

    @State private var isVisible = false

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let stage = SanctuaryStage.stage(forXP: totalXP)

        sanctuaryLink(stage: stage, palette: palette)
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
    }

    @ViewBuilder
    private func sanctuaryLink(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let link = NavigationLink(value: TodayRoute.sanctuary) {
            HStack(spacing: 14) {
                floatingDiorama(stage: stage, palette: palette)
                stageDetails(stage: stage, palette: palette)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
            .card3DTilt(maxTilt: 5, cornerRadius: SanctuaryRadius.hero, specularGlare: false, enableGyro: true)
        }
        .buttonStyle(.plain)

        if let transitionNamespace {
            link.matchedTransitionSource(id: "sanctuaryHero", in: transitionNamespace)
        } else {
            link
        }
    }

    private func floatingDiorama(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        LivingSanctuaryIslandView(
            stage: stage,
            size: 100,
            cornerRadius: 14,
            palette: palette,
            interactive: false,
            enableGyro: false,
            showHintPill: false,
            isVisible: isVisible,
            stageProgress: stage.progress(forXP: totalXP)
        )
    }

    private func stageDetails(stage: SanctuaryStage, palette: SanctuaryPalette) -> some View {
        let ratio = stage.progress(forXP: totalXP)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L("Stage %lld of %lld", stage.rawValue, SanctuaryStage.allCases.count))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(palette.accentSurface, in: Capsule())
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
            }

            Text(stage.title)
                .font(.title3.bold())
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            SanctuaryProgressBar(
                progress: ratio,
                tint: palette.primaryAccent,
                trackColor: palette.subtleFill,
                height: 6
            )

            HStack {
                Text(L("%lld XP", totalXP))
                    .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: totalXP)
                Spacer()
                if let next = stage.nextStage {
                    Text(L("%lld XP to %@", max(0, next.minimumXP - totalXP), next.title))
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    Text("Max stage reached")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

// MARK: - Mindful Hub Quick Actions (3D Sculptural Previews on Native Apple Cards)

struct BentoQuickActionsRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let earnedAchievementsCount: Int
    let totalAchievementsCount: Int

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        LazyVGrid(columns: columns, spacing: 10) {
            NavigationLink(value: TodayRoute.meditation) {
                BentoQuickActionTile(
                    title: "Meditate",
                    badge: L("%lldm", MeditationLibrary.featured.displayMinutes),
                    systemImage: "moon.stars.fill",
                    artworkAsset: "med_cat_sleep",
                    artworkShape: .rounded(12),
                    accentColor: palette.calmIndigo,
                    palette: palette
                )
            }
            NavigationLink(value: TodayRoute.breathing) {
                BentoQuickActionTile(
                    title: "Breathing",
                    badge: "4-4-4",
                    systemImage: "wind",
                    artworkAsset: "breath_box",
                    artworkShape: .rounded(12),
                    accentColor: palette.breathTeal,
                    palette: palette
                )
            }
            NavigationLink(value: TodayRoute.quests) {
                BentoQuickActionTile(
                    title: "Quests",
                    badge: "3",
                    systemImage: "flame.fill",
                    artworkAsset: "achievement_streak_7",
                    artworkShape: .rounded(12),
                    accentColor: palette.streakFlame,
                    palette: palette
                )
            }
            NavigationLink(value: TodayRoute.trophyVault) {
                BentoQuickActionTile(
                    title: "Trophies",
                    badge: "\(earnedAchievementsCount)/\(totalAchievementsCount)",
                    systemImage: "trophy.fill",
                    artworkAsset: "achievement_zen",
                    artworkShape: .circle,
                    accentColor: palette.accentGold,
                    palette: palette
                )
            }
        }
        .buttonStyle(.tactile)
    }
}

private struct BentoQuickActionTile: View {
    let title: LocalizedStringKey
    let badge: String
    let systemImage: String
    let artworkAsset: String?
    let artworkShape: SanctuaryArtworkShape
    let accentColor: Color
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 6) {
            if let artworkAsset, BundledAssetRegistry.hasImage(named: artworkAsset) {
                SanctuaryArtworkPortal(
                    assetName: artworkAsset,
                    size: 44,
                    shape: artworkShape,
                    borderWidth: 0.75
                )
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .symbolRenderingMode(.hierarchical)
                    .frame(width: 44, height: 44)
                    .background(accentColor.opacity(palette.isDark ? 0.16 : 0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Text(badge)
                .font(.system(.caption2, design: .rounded).weight(.medium).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

// MARK: - Native Segmented Intensity Selector

struct IntensitySelector3D: View {
    @Binding var selection: PracticeIntensity?

    private let options: [PracticeIntensity?] = [nil, .restore, .balanced, .energize]

    var body: some View {
        Picker(L("Tune today's energy"), selection: $selection) {
            ForEach(options, id: \.self) { opt in
                Text(opt?.title ?? L("intensity.auto"))
                    .tag(opt)
            }
        }
        .pickerStyle(.segmented)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityLabel(L("Tune today's energy"))
    }
}

// MARK: - Activity Progress Card

struct ProgressHub3D: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let weeklyDone: Int, weeklyTarget: Int
    let weeklyProgress: Double
    let level: Int, xpProgress: Double, xpInto: Int, xpNext: Int

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        HStack(spacing: 18) {
            concentricRings(palette: palette)
            metricsColumn(palette: palette)
            Spacer(minLength: 0)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func concentricRings(palette: SanctuaryPalette) -> some View {
        let outerTrim = CGFloat(max(0.0, min(weeklyProgress, 1.0)))
        let innerTrim = CGFloat(max(0.0, min(xpProgress, 1.0)))
        let ringAnim = SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)

        return ZStack {
            Circle().stroke(palette.accentSurface, lineWidth: 9).frame(width: 82, height: 82)
            Circle().stroke(palette.subtleFill, lineWidth: 9).frame(width: 60, height: 60)

            Circle()
                .trim(from: 0, to: outerTrim)
                .stroke(palette.primaryAccent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .frame(width: 82, height: 82)
                .rotationEffect(.degrees(-90))
                .animation(ringAnim, value: outerTrim)

            Circle()
                .trim(from: 0, to: innerTrim)
                .stroke(palette.streakFlame, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .frame(width: 60, height: 60)
                .rotationEffect(.degrees(-90))
                .animation(ringAnim, value: innerTrim)

            Text("\(level)")
                .font(.system(.subheadline, design: .rounded).bold().monospacedDigit())
                .foregroundStyle(palette.textPrimary)
        }
        .frame(width: 88, height: 88)
        .accessibilityHidden(true)
    }

    private func metricsColumn(palette: SanctuaryPalette) -> some View {
        let numAnim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Weekly Goal")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(weeklyDone)")
                        .font(SanctuaryFont.roundedMetric(20))
                        .foregroundStyle(palette.textPrimary)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(numAnim, value: weeklyDone)
                    Text(L("/ %lld days", weeklyTarget))
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(L("Yoga Level %lld", level))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(xpInto)")
                        .font(SanctuaryFont.roundedMetric(16))
                        .foregroundStyle(palette.primaryAccent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(numAnim, value: xpInto)
                    Text("/ \(L("%lld XP", xpNext))")
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }
}

// MARK: - Unified Activity Metrics Strip

struct BentoStatsCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let minutes: Int, streak: Int
    let mood: String
    let onTapMinutes: () -> Void, onTapStreak: () -> Void, onTapMood: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        HStack(spacing: 0) {
            Button(action: onTapMinutes) {
                StatStripColumn(
                    title: "Minutes",
                    value: "\(minutes)",
                    icon: "clock.fill",
                    color: palette.primaryAccent,
                    palette: palette,
                    isNumeric: true
                )
            }

            Divider()
                .overlay(palette.border)
                .frame(height: 36)

            Button(action: onTapStreak) {
                StatStripColumn(
                    title: "Streak",
                    value: "\(streak)",
                    icon: "flame.fill",
                    color: palette.streakFlame,
                    palette: palette,
                    isNumeric: true,
                    bounceTrigger: streak
                )
            }

            Divider()
                .overlay(palette.border)
                .frame(height: 36)

            Button(action: onTapMood) {
                StatStripColumn(
                    title: "Mood",
                    value: mood,
                    icon: "heart.fill",
                    color: palette.calmIndigo,
                    palette: palette,
                    isNumeric: false
                )
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct StatStripColumn: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: LocalizedStringKey
    let value: String
    let icon: String
    let color: Color
    let palette: SanctuaryPalette
    let isNumeric: Bool
    var bounceTrigger: Int?

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .sanctuarySymbolBounce(value: bounceTrigger)
                Text(value)
                    .font(isNumeric ? SanctuaryFont.roundedMetric(18) : .subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(reduceMotion ? .identity : (isNumeric ? .numericText() : .opacity))
                    .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: value)
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }
}
