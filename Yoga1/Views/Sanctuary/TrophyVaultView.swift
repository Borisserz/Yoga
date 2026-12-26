import Foundation
internal import SwiftUI

private struct VaultShareTarget: Identifiable { let id: String }

/// Borderless 3-column Apple Fitness Awards Trophy Vault with zoom 360° medal inspection.
struct TrophyVaultView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    @State private var inspectedAchievement: AchievementDefinition?
    @Namespace private var trophyNamespace

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var unlockedAchievements: [AchievementDefinition] {
        AchievementDefinition.allAchievements.filter { app.earnedAchievements.contains($0.id) }
    }

    private var lockedAchievements: [AchievementDefinition] {
        AchievementDefinition.allAchievements.filter { !app.earnedAchievements.contains($0.id) }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(L("%lld of %lld unlocked", app.earnedAchievements.count, AchievementDefinition.allAchievements.count))
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 2)

                if !unlockedAchievements.isEmpty {
                    awardSection(
                        title: L("Unlocked"),
                        achievements: unlockedAchievements,
                        isUnlocked: true,
                        palette: palette
                    )
                }

                if !lockedAchievements.isEmpty {
                    awardSection(
                        title: L("Locked"),
                        achievements: lockedAchievements,
                        isUnlocked: false,
                        palette: palette
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(L("Trophy Vault"))
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $inspectedAchievement) { achievement in
            TrophyInspectionSheet(
                achievement: achievement,
                isUnlocked: app.earnedAchievements.contains(achievement.id),
                progress: achievement.progress(for: app)
            )
            .navigationTransition(.zoom(sourceID: achievement.id, in: trophyNamespace))
        }
    }

    private func awardSection(
        title: String,
        achievements: [AchievementDefinition],
        isUnlocked: Bool,
        palette: SanctuaryPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 2)

            LazyVGrid(columns: columns, spacing: 18) {
                ForEach(achievements) { achievement in
                    let progress = achievement.progress(for: app)
                    Button {
                        HapticsManager.shared.playLightImpact()
                        inspectedAchievement = achievement
                    } label: {
                        TrophyGridCell(
                            achievement: achievement,
                            isUnlocked: isUnlocked,
                            progress: progress,
                            palette: palette
                        )
                    }
                    .buttonStyle(.plain)
                    .matchedTransitionSource(id: achievement.id, in: trophyNamespace)
                }
            }
        }
    }
}

private struct TrophyGridCell: View {
    let achievement: AchievementDefinition
    let isUnlocked: Bool
    let progress: Double
    let palette: SanctuaryPalette

    var body: some View {
        let clamped = progress.isFinite ? min(max(progress, 0), 1) : 0

        VStack(spacing: 8) {
            TrophyMedallion3DView(
                achievement: achievement,
                isUnlocked: isUnlocked,
                progress: progress,
                size: 84,
                interactiveSpin: false
            )

            Text(achievement.title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.82)
                .frame(minHeight: 32, alignment: .top)

            if !isUnlocked {
                Text(L("score.percent", Int(clamped * 100)))
                    .font(.system(.caption, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct TrophyInspectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let achievement: AchievementDefinition
    let isUnlocked: Bool
    let progress: Double

    @State private var shareTarget: VaultShareTarget?

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 4)
                TrophyMedallion3DView(
                    achievement: achievement,
                    isUnlocked: isUnlocked,
                    progress: progress,
                    size: 204,
                    interactiveSpin: true
                )
                Text(L("Drag to spin 360° • Tap to flip"))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)

                VStack(spacing: 6) {
                    Text(achievement.category.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.primaryAccent)
                    Text(achievement.title)
                        .font(.title2.bold())
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(achievement.description)
                        .font(.body)
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }

                statusFooter(palette: palette)
                Spacer(minLength: 8)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Done")) { dismiss() }
                        .tint(palette.primaryAccent)
                }
            }
            .sheet(item: $shareTarget) { target in
                AchievementShareSheet(achievementKey: target.id)
            }
        }
    }

    @ViewBuilder
    private func statusFooter(palette: SanctuaryPalette) -> some View {
        if isUnlocked {
            Button {
                HapticsManager.shared.playLightImpact()
                shareTarget = VaultShareTarget(id: achievement.id)
            } label: {
                Label(L("Share"), systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .foregroundStyle(palette.onPrimaryAccent)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)
        } else {
            let clamped = progress.isFinite ? min(max(progress, 0), 1) : 0
            VStack(spacing: 10) {
                SanctuaryProgressBar(
                    progress: clamped,
                    tint: palette.primaryAccent,
                    trackColor: palette.subtleFill,
                    height: 6
                )
                Text(L("Progress: %lld%%", Int(clamped * 100)))
                    .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                Text(L("Keep practicing to unlock"))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(16)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
    }
}
