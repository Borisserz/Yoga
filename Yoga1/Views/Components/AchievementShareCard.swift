internal import SwiftUI
import UIKit

enum ShareCardFormat: String, CaseIterable, Identifiable, Sendable {
    case card
    case story

    var id: String { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .card: return "Card"
        case .story: return "Story 9:16"
        }
    }
}

/// A sheet that renders a shareable achievement card or 9:16 Sanctuary Postcard
/// to an opaque bitmap and offers a native `ShareLink`.
struct AchievementShareSheet: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let achievementKey: String
    @State private var selectedFormat: ShareCardFormat = .card
    @State private var rendered: Image?

    init(achievementKey: String) {
        self.achievementKey = achievementKey
    }

    private var resolvedTitle: String {
        AchievementDefinition.resolvedTitle(forKey: achievementKey)
    }

    private var currentStage: SanctuaryStage {
        SanctuaryStage.stage(forXP: app.totalXP)
    }

    private var classicCard: AchievementCard {
        AchievementCard(
            achievementKey: achievementKey,
            achievementTitle: resolvedTitle,
            userName: app.displayName,
            level: app.level,
            streak: app.streakDays,
            minutes: app.completedMinutes
        )
    }

    private var storyPostcard: SanctuaryPostcardView {
        SanctuaryPostcardView(
            achievementKey: achievementKey,
            achievementTitle: resolvedTitle,
            userName: app.displayName,
            level: app.level,
            streak: app.streakDays,
            minutes: app.completedMinutes,
            stage: currentStage
        )
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: false)

                VStack(spacing: 18) {
                    Picker("Format", selection: $selectedFormat) {
                        ForEach(ShareCardFormat.allCases) { format in
                            Text(format.titleKey).tag(format)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    Spacer(minLength: 0)

                    Group {
                        if selectedFormat == .card {
                            classicCard
                                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                                        .strokeBorder(SanctuaryPalette.night.primaryAccent.opacity(0.32), lineWidth: 1.4)
                                )
                        } else {
                            storyPostcard
                                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                                        .strokeBorder(SanctuaryPalette.night.accentGold.opacity(0.35), lineWidth: 1.4)
                                )
                                .scaleEffect(0.68)
                                .frame(width: 360 * 0.68, height: 640 * 0.68)
                        }
                    }
                    .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.18), radius: 16, y: 8)

                    Spacer(minLength: 0)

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
            .onChange(of: selectedFormat) { _, _ in
                HapticsManager.shared.playSelection()
                renderCard()
            }
        }
    }

    @MainActor
    static func renderUIImage<V: View>(for card: V, scale: CGFloat = 3) -> UIImage? {
        let renderer = ImageRenderer(
            content: card.environment(\.locale, AppLanguageManager.formattingLocale)
        )
        renderer.isOpaque = true
        renderer.scale = scale
        return renderer.uiImage
    }

    @MainActor
    private func renderCard() {
        let image: UIImage?
        switch selectedFormat {
        case .card:
            image = Self.renderUIImage(for: classicCard)
        case .story:
            image = Self.renderUIImage(for: storyPostcard)
        }
        if let image {
            rendered = Image(uiImage: image)
        }
    }
}

// MARK: - Classic Card (4:5 Opaque Edge-to-Edge)

struct AchievementCard: View {
    let achievementKey: String
    let achievementTitle: String
    let userName: String
    let level: Int
    let streak: Int
    let minutes: Int

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0x0C1715),
                    Color(hex: 0x16362E),
                    Color(hex: 0x1E4B40)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [SanctuaryPalette.night.primaryAccent.opacity(0.20), .clear],
                center: .top,
                startRadius: 10,
                endRadius: 220
            )

            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Image(systemName: "figure.yoga")
                        .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                    Text("Yoga Coach & relax")
                        .font(SanctuaryFont.roundedTitle(15))
                    Spacer()
                }
                .foregroundStyle(.white.opacity(0.92))

                ShareMedalArtwork(achievementKey: achievementKey, size: 120)
                    .padding(.top, 4)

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
        }
        .frame(width: 340, height: 420)
    }
}

// MARK: - 9:16 Sanctuary Story Postcard (1080x1920 @3x)

struct SanctuaryPostcardView: View {
    let achievementKey: String
    let achievementTitle: String
    let userName: String
    let level: Int
    let streak: Int
    let minutes: Int
    let stage: SanctuaryStage

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0x0A1210),
                    Color(hex: 0x122621),
                    Color(hex: 0x19362E),
                    Color(hex: 0x0F1C19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [SanctuaryPalette.night.primaryAccent.opacity(0.24), .clear],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 16,
                endRadius: 230
            )

            RadialGradient(
                colors: [SanctuaryPalette.night.accentGold.opacity(0.16), .clear],
                center: UnitPoint(x: 0.85, y: 0.14),
                startRadius: 8,
                endRadius: 180
            )

            VStack(spacing: 22) {
                HStack(spacing: 8) {
                    Image(systemName: "figure.yoga")
                        .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                    Text("Yoga Coach & relax")
                        .font(SanctuaryFont.roundedTitle(14))
                    Spacer()
                    Label(stage.title, systemImage: stage.symbolName)
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(SanctuaryPalette.night.accentGold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.10), in: Capsule())
                        .overlay(Capsule().strokeBorder(SanctuaryPalette.night.accentGold.opacity(0.35), lineWidth: 1))
                }
                .foregroundStyle(.white.opacity(0.92))

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .strokeBorder(SanctuaryPalette.night.primaryAccent.opacity(0.24), lineWidth: 1)
                        .frame(width: 196, height: 196)
                    Circle()
                        .strokeBorder(SanctuaryPalette.night.accentGold.opacity(0.20), lineWidth: 1)
                        .frame(width: 170, height: 170)

                    ShareMedalArtwork(achievementKey: achievementKey, size: 146)
                }

                VStack(spacing: 8) {
                    Text("SANCTUARY POSTCARD")
                        .font(SanctuaryFont.roundedCaption(10))
                        .tracking(1.8)
                        .foregroundStyle(SanctuaryPalette.night.primaryAccent)

                    Text(achievementTitle)
                        .font(SanctuaryFont.serifDisplay(28))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)

                    Text(userName)
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(.white.opacity(0.84))
                }

                Text("Breathe in stillness, grow in balance.")
                    .font(SanctuaryFont.serifSubtitle(15))
                    .italic()
                    .foregroundStyle(SanctuaryPalette.night.accentGold.opacity(0.92))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)

                HStack(spacing: 12) {
                    CardStat(value: "\(level)", label: "Level")
                    CardStat(value: "\(streak)", label: "Streak")
                    CardStat(value: "\(minutes)", label: "Minutes")
                }

                Spacer(minLength: 4)

                Text(stage.subtitle)
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(.white.opacity(0.58))
                    .multilineTextAlignment(.center)
            }
            .padding(28)
        }
        .frame(width: 360, height: 640)
    }
}

private struct ShareMedalArtwork: View {
    let achievementKey: String
    let size: CGFloat

    var body: some View {
        let imageName = achievementKey.replacingOccurrences(of: ".", with: "_")
        if BundledAssetRegistry.hasImage(named: imageName) {
            Image(decorative: imageName)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.65), SanctuaryPalette.night.primaryAccent.opacity(0.45)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2
                    )
                )
                .shadow(color: .black.opacity(0.35), radius: 10)
        } else {
            Image(systemName: "medal.fill")
                .font(.system(size: size * 0.54))
                .foregroundStyle(SanctuaryPalette.night.secondaryAccent)
                .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
        }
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
