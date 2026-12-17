internal import SwiftUI

struct ProfileStatsGridView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let app: AppState
    let onTapMinutes: () -> Void
    let onTapAI: () -> Void
    let onTapStreak: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        LazyVGrid(columns: columns, spacing: 12) {
            levelCard(palette: palette)
            minutesCard(palette: palette)
            aiAccuracyCard(palette: palette)
            streakCard(palette: palette)
        }
    }

    private func levelCard(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Level Progress")
                .font(SanctuaryFont.roundedCaption(11))
                .foregroundStyle(palette.textSecondary)

            HStack(spacing: 8) {
                LevelRing(level: app.level, progress: app.levelProgress)
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("Lvl %lld", app.level))
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(L("xp.total", app.totalXP))
                        .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func minutesCard(palette: SanctuaryPalette) -> some View {
        Button {
            HapticsManager.shared.playLightImpact()
            onTapMinutes()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Total Practice")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)

                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(palette.calmIndigo.opacity(0.16))
                            .frame(width: 36, height: 36)
                        Image(systemName: "clock.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(palette.calmIndigo)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("%lld min", app.completedMinutes))
                            .font(SanctuaryFont.roundedMetric(14))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("Time in flow")
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func aiAccuracyCard(palette: SanctuaryPalette) -> some View {
        Button {
            HapticsManager.shared.playLightImpact()
            onTapAI()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Last AI Accuracy")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)

                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(palette.primaryAccent.opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 16))
                            .foregroundStyle(palette.primaryAccent)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        if app.lastSessionScore > 0 {
                            Text(L("score.percent", app.lastSessionScore))
                                .font(SanctuaryFont.roundedMetric(14))
                                .foregroundStyle(palette.primaryAccent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        } else {
                            Text("—")
                                .font(SanctuaryFont.roundedMetric(14))
                                .foregroundStyle(palette.textSecondary)
                                .accessibilityLabel(L("No data yet"))
                        }
                        Text("Technique score")
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func streakCard(palette: SanctuaryPalette) -> some View {
        Button {
            HapticsManager.shared.playLightImpact()
            onTapStreak()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Consistency")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)

                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(palette.secondaryAccent.opacity(0.16))
                            .frame(width: 36, height: 36)
                        Image(systemName: "flame.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(palette.secondaryAccent)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("%lld days", app.streakDays))
                            .font(SanctuaryFont.roundedMetric(14))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("Current streak")
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
