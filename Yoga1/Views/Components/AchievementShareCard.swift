internal import SwiftUI

/// A sheet that renders a shareable achievement card to an image and offers a
/// native `ShareLink` so the user can post it to social apps, Messages, etc.
struct AchievementShareSheet: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let achievementKey: String
    @State private var rendered: Image?

    init(achievementKey: String) {
        self.achievementKey = achievementKey
    }

    private var card: AchievementCard {
        AchievementCard(
            achievementKey: achievementKey,
            achievementTitle: AchievementDefinition.resolvedTitle(forKey: achievementKey),
            userName: app.displayName,
            level: app.level,
            streak: app.streakDays,
            minutes: app.completedMinutes
        )
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: false)

                VStack(spacing: 24) {
                    card
                        .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.18), radius: 16, y: 8)
                        .padding(.top, 12)

                    if let rendered {
                        ShareLink(
                            item: rendered,
                            preview: SharePreview(L("My yoga achievement"), image: rendered)
                        ) {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .font(SanctuaryFont.roundedTitle(16))
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(palette.primaryAccent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .foregroundStyle(ctaForeground)
                                .shadow(color: palette.primaryAccent.opacity(0.28), radius: 8, y: 4)
                        }
                        .padding(.horizontal)
                    } else {
                        ProgressView()
                            .tint(palette.primaryAccent)
                    }

                    Spacer()
                }
                .padding()
            }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Share Achievement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear(perform: renderCard)
        }
    }

    @MainActor
    private func renderCard() {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            rendered = Image(uiImage: uiImage)
        }
    }
}

// MARK: - The card

struct AchievementCard: View {
    let achievementKey: String
    let achievementTitle: String
    let userName: String
    let level: Int
    let streak: Int
    let minutes: Int

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "figure.yoga")
                    .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                Text("Yoga Coach & relax")
                    .font(SanctuaryFont.roundedTitle(15))
                Spacer()
            }
            .foregroundStyle(.white.opacity(0.92))

            let imageName = achievementKey.replacingOccurrences(of: ".", with: "_")
            if UIImage(named: imageName) != nil {
                Image(decorative: imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.35), radius: 8)
                    .padding(.top, 4)
            } else {
                Image(systemName: "medal.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(SanctuaryPalette.night.secondaryAccent)
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                    .padding(.top, 4)
            }

            VStack(spacing: 6) {
                Text("Achievement unlocked")
                    .font(SanctuaryFont.roundedCaption(11))
                    .textCase(.uppercase)
                    .tracking(1.1)
                    .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                Text(achievementTitle)
                    .font(SanctuaryFont.serifTitle(22))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                Text(userName)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(.white.opacity(0.85))
            }

            HStack(spacing: 14) {
                CardStat(value: "\(level)", label: "Level")
                CardStat(value: "\(streak)", label: "Streak")
                CardStat(value: "\(minutes)", label: "Minutes")
            }
            .padding(.top, 4)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(width: 340, height: 420)
        .background(
            LinearGradient(
                colors: [
                    Color(hex: 0x0C1715),
                    Color(hex: 0x16362E),
                    Color(hex: 0x1E4B40)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(SanctuaryPalette.night.primaryAccent.opacity(0.28), lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

private struct CardStat: View {
    let value: String
    let label: LocalizedStringKey

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(SanctuaryFont.roundedMetric(20))
                .foregroundStyle(.white)
            Text(label)
                .font(SanctuaryFont.roundedCaption(10))
                .foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }
}
