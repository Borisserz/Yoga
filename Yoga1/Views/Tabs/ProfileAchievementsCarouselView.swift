internal import SwiftUI

struct ProfileAchievementsCarouselView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let earnedAchievements: [String]
    let onShare: (String) -> Void

    @State private var currentAchievementIndex = 0

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let cardAnim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Achievements")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                NavigationLink {
                    TrophyVaultView()
                } label: {
                    HStack(spacing: 4) {
                        Text("Explore Vault")
                            .font(SanctuaryFont.roundedCaption(12))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.primaryAccent.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                TabView(selection: $currentAchievementIndex) {
                    ForEach(0..<AchievementDefinition.allAchievements.count, id: \.self) { index in
                        let achievement = AchievementDefinition.allAchievements[index]
                        let isUnlocked = earnedAchievements.contains(achievement.id)
                        AchievementCarouselCard(
                            achievement: achievement,
                            isUnlocked: isUnlocked,
                            palette: palette,
                            onShare: {
                                onShare(achievement.id)
                            }
                        )
                        .padding(.horizontal, 8)
                        .scaleEffect(currentAchievementIndex == index ? 1.0 : 0.92)
                        .opacity(currentAchievementIndex == index ? 1.0 : 0.55)
                        .animation(cardAnim, value: currentAchievementIndex)
                        .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .frame(height: 256)

                HStack(spacing: 6) {
                    ForEach(0..<AchievementDefinition.allAchievements.count, id: \.self) { index in
                        let isActive = (currentAchievementIndex == index)
                        Capsule()
                            .fill(isActive ? palette.primaryAccent : palette.border)
                            .frame(width: isActive ? 16 : 6, height: 6)
                            .animation(cardAnim, value: currentAchievementIndex)
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 8)
            }
        }
    }
}

// MARK: - Carousel Card Subview

private struct AchievementCarouselCard: View {
    let achievement: AchievementDefinition
    let isUnlocked: Bool
    let palette: SanctuaryPalette
    let onShare: () -> Void

    var body: some View {
        let cardTint = isUnlocked ? achievement.gradient.first?.opacity(palette.isDark ? 0.14 : 0.10) : nil
        let activeForeground: Color = palette.isDark ? .black : .white

        VStack(spacing: 12) {
            ZStack {
                TrophyMedallion3DView(
                    achievement: achievement,
                    isUnlocked: isUnlocked,
                    progress: isUnlocked ? 1.0 : 0.0,
                    size: 84,
                    interactiveSpin: false
                )

                if !isUnlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                        .padding(6)
                        .background(palette.elevatedSurface, in: Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                        .offset(x: 28, y: 28)
                }
            }
            .padding(.top, 14)

            VStack(spacing: 4) {
                Text(achievement.title)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(achievement.description)
                    .font(SanctuaryFont.roundedBody(11))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .frame(minHeight: 30)
            }
            .padding(.horizontal, 12)

            Spacer(minLength: 0)

            if isUnlocked {
                Button(action: onShare) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10, weight: .bold))
                        Text("Share")
                            .font(SanctuaryFont.roundedCaption(11))
                    }
                    .foregroundStyle(activeForeground)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 14)
            } else {
                Text("Locked")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(palette.elevatedSurface, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                    .padding(.bottom, 14)
            }
        }
        .frame(width: 204, height: 236)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: cardTint)
    }
}
