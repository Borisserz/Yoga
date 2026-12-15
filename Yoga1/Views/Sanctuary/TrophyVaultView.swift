import Foundation
internal import SwiftUI

private struct VaultShareTarget: Identifiable { let id: String }

/// Interactive 2-column Trophy Vault with category filters, 3D tilt cards, and 360° medal inspection.
struct TrophyVaultView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedCategory: AchievementCategory?
    @State private var inspectedAchievement: AchievementDefinition?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    private var filteredAchievements: [AchievementDefinition] {
        AchievementDefinition.allAchievements.filter { selectedCategory == nil || $0.category == selectedCategory }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        ZStack {
            SanctuaryBackdropView(animate: true)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    headerBanner(palette: palette)
                        .sanctuaryScrollCard()
                    categoryFilterRow(palette: palette)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(filteredAchievements) { achievement in
                            let isUnlocked = app.earnedAchievements.contains(achievement.id)
                            let progress = achievement.progress(for: app)
                            Button {
                                HapticsManager.shared.playLightImpact()
                                inspectedAchievement = achievement
                            } label: {
                                TrophyGridCell(achievement: achievement, isUnlocked: isUnlocked, progress: progress, palette: palette)
                            }
                            .buttonStyle(.plain)
                            .sanctuaryScrollCard()
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        }
        .navigationTitle(String(localized: "Trophy Vault"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .sheet(item: $inspectedAchievement) { achievement in
            TrophyInspectionSheet(
                achievement: achievement,
                isUnlocked: app.earnedAchievements.contains(achievement.id),
                progress: achievement.progress(for: app)
            )
        }
    }

    private func headerBanner(palette: SanctuaryPalette) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(String(localized: "Achievements")).font(SanctuaryFont.serifTitle(22)).foregroundStyle(palette.textPrimary)
                Text(L("%lld of %lld unlocked", app.earnedAchievements.count, AchievementDefinition.allAchievements.count))
                    .font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Text("\(app.earnedAchievements.count)/\(AchievementDefinition.allAchievements.count)")
                .font(SanctuaryFont.roundedMetric(20)).foregroundStyle(palette.primaryAccent)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(reduceMotion ? nil : .snappy, value: app.earnedAchievements.count)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(palette.primaryAccent.opacity(0.14), in: Capsule())
        }
        .padding(16).sanctuaryGlass(cornerRadius: 22)
    }

    private func categoryFilterRow(palette: SanctuaryPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: String(localized: "All"), isSelected: selectedCategory == nil, palette: palette) {
                    selectedCategory = nil
                }
                ForEach(AchievementCategory.allCases) { category in
                    filterChip(title: category.title, isSelected: selectedCategory == category, palette: palette) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterChip(title: String, isSelected: Bool, palette: SanctuaryPalette, action: @escaping () -> Void) -> some View {
        Button {
            HapticsManager.shared.playLightImpact()
            action()
        } label: {
            Text(title).font(SanctuaryFont.roundedCaption(13))
                .foregroundStyle(isSelected ? (palette.isDark ? Color.black : Color.white) : palette.textPrimary)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(isSelected ? palette.primaryAccent : palette.elevatedSurface.opacity(0.85)))
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct TrophyGridCell: View {
    let achievement: AchievementDefinition
    let isUnlocked: Bool
    let progress: Double
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 12) {
            TrophyMedallion3DView(achievement: achievement, isUnlocked: isUnlocked, progress: progress, size: 86, interactiveSpin: false)
            VStack(spacing: 4) {
                Text(achievement.title).font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)
                    .multilineTextAlignment(.center).lineLimit(2).frame(minHeight: 36)
                if isUnlocked {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 11, weight: .bold))
                            .sanctuarySymbolBounce(value: isUnlocked)
                        Text(String(localized: "Unlocked"))
                    }
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                } else {
                    progressCapsule
                }
            }
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 12).padding(.vertical, 16)
        .sanctuaryGlass(cornerRadius: 22).card3DTilt(maxTilt: 8, cornerRadius: 22, specularGlare: true)
    }

    private var progressCapsule: some View {
        let clamped = progress.isFinite ? min(max(progress, 0), 1) : 0
        return VStack(spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border)
                    Capsule().fill(palette.primaryAccent.opacity(0.75)).frame(width: max(4, geo.size.width * clamped))
                }
            }
            .frame(height: 6).padding(.horizontal, 12)
            Text(L("score.percent", Int(clamped * 100)))
                .font(SanctuaryFont.roundedCaption(10))
                .foregroundStyle(palette.textSecondary)
        }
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
            ZStack {
                SanctuaryBackdropView(animate: true)
                VStack(spacing: 18) {
                    Spacer(minLength: 4)
                    TrophyMedallion3DView(achievement: achievement, isUnlocked: isUnlocked, progress: progress, size: 200, interactiveSpin: true)
                    Text(String(localized: "Drag to spin 360° • Tap to flip"))
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                    VStack(spacing: 8) {
                        Text(achievement.category.title.uppercased())
                            .font(SanctuaryFont.roundedCaption(11))
                            .tracking(1.2)
                            .foregroundStyle(palette.primaryAccent)
                        Text(achievement.title).font(SanctuaryFont.serifDisplay(26)).foregroundStyle(palette.textPrimary).multilineTextAlignment(.center)
                        Text(achievement.description).font(SanctuaryFont.roundedBody(15)).foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center).padding(.horizontal, 12)
                    }
                    statusFooter(palette: palette)
                    Spacer(minLength: 8)
                }
                .padding(24)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Done")) { dismiss() } }
            }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .sheet(item: $shareTarget) { target in AchievementShareSheet(achievementKey: target.id) }
        }
    }

    @ViewBuilder
    private func statusFooter(palette: SanctuaryPalette) -> some View {
        if isUnlocked {
            Button {
                HapticsManager.shared.playLightImpact()
                shareTarget = VaultShareTarget(id: achievement.id)
            } label: {
                Label(String(localized: "Share"), systemImage: "square.and.arrow.up")
                    .font(SanctuaryFont.roundedTitle(16))
                    .foregroundStyle(palette.isDark ? Color.black : Color.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(palette.primaryAccent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
        } else {
            let clamped = progress.isFinite ? min(max(progress, 0), 1) : 0
            VStack(spacing: 8) {
                ProgressView(value: clamped).tint(palette.primaryAccent)
                Text(L("Progress: %lld%%", Int(clamped * 100))).font(SanctuaryFont.roundedCaption(13)).foregroundStyle(palette.textSecondary)
                Text(String(localized: "Keep practicing to unlock")).font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.textSecondary)
            }
            .padding(16).sanctuaryGlass(cornerRadius: 20)
        }
    }
}
