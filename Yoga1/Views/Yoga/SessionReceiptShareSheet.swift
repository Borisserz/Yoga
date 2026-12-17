internal import SwiftUI
import UIKit

/// Share sheet rendering an opaque 9:16 Yoga Session Receipt for Stories or Messages.
struct SessionReceiptShareSheet: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let planTitle: String
    let completedPoseCount: Int
    let awardedMinutes: Int
    let earnedXP: Int
    let streakDays: Int
    let totalXP: Int

    @State private var rendered: Image?

    private var receiptCard: SessionReceiptCard {
        SessionReceiptCard(
            planTitle: planTitle,
            userName: app.displayName,
            completedPoseCount: completedPoseCount,
            awardedMinutes: awardedMinutes,
            earnedXP: earnedXP,
            streakDays: streakDays,
            stage: SanctuaryStage.stage(forXP: totalXP)
        )
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: false)

                VStack(spacing: 18) {
                    Spacer(minLength: 0)

                    receiptCard
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(SanctuaryPalette.night.primaryAccent.opacity(0.35), lineWidth: 1.4)
                        )
                        .scaleEffect(0.68)
                        .frame(width: 360 * 0.68, height: 640 * 0.68)
                        .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.18), radius: 16, y: 8)

                    Spacer(minLength: 0)

                    if let rendered {
                        ShareLink(
                            item: rendered,
                            preview: SharePreview(planTitle, image: rendered)
                        ) {
                            Label("Share Receipt", systemImage: "square.and.arrow.up")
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
            .navigationTitle("Session Receipt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear(perform: renderReceipt)
        }
    }

    @MainActor
    private func renderReceipt() {
        let renderer = ImageRenderer(
            content: receiptCard.environment(\.locale, AppLanguageManager.formattingLocale)
        )
        renderer.isOpaque = true
        renderer.scale = 3
        if let image = renderer.uiImage {
            rendered = Image(uiImage: image)
        }
    }
}

/// Opaque 9:16 Obsidian Sanctuary session receipt for Story sharing.
struct SessionReceiptCard: View {
    let planTitle: String
    let userName: String
    let completedPoseCount: Int
    let awardedMinutes: Int
    let earnedXP: Int
    let streakDays: Int
    let stage: SanctuaryStage

    private let night = SanctuaryPalette.night

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x0A1312), Color(hex: 0x122E27), Color(hex: 0x1A3D34)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [night.primaryAccent.opacity(0.22), .clear],
                center: .top,
                startRadius: 12,
                endRadius: 340
            )

            VStack(spacing: 18) {
                HStack(spacing: 8) {
                    Image(systemName: "figure.yoga")
                        .foregroundStyle(night.primaryAccent)
                    Text("Yoga Coach & relax")
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(.white.opacity(0.75))
                }

                Spacer(minLength: 4)

                VStack(spacing: 8) {
                    Text("SESSION RECEIPT")
                        .font(SanctuaryFont.roundedCaption(10))
                        .tracking(2.0)
                        .foregroundStyle(night.accentGold)

                    Text(planTitle)
                        .font(SanctuaryFont.serifDisplay(28))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)

                    let formattedDate = Date().formatted(
                        Date.FormatStyle(date: .abbreviated, time: .shortened)
                            .locale(AppLanguageManager.formattingLocale)
                    )
                    Text("\(userName) · \(formattedDate)")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(.white.opacity(0.68))
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    receiptTile(title: "Poses Completed", value: "\(completedPoseCount)", tint: night.primaryAccent)
                    receiptTile(title: "Time Spent", value: L("%lld min", awardedMinutes), tint: night.secondaryAccent)
                    receiptTile(title: "XP Earned", value: L("+%lld XP", earnedXP), tint: night.accentGold)
                    receiptTile(title: "Streak", value: L("%lld d", streakDays), tint: night.streakFlame)
                }

                HStack(spacing: 10) {
                    Image(systemName: stage.symbolName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(night.primaryAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Living Sanctuary")
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(stage.title)
                            .font(SanctuaryFont.roundedTitle(14))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                }
                .padding(14)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(night.primaryAccent.opacity(0.28), lineWidth: 1)
                )

                Spacer(minLength: 4)

                Text("Mindful Practice")
                    .font(SanctuaryFont.roundedCaption(11))
                    .tracking(1.4)
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 34)
        }
        .frame(width: 360, height: 640)
    }

    private func receiptTile(title: LocalizedStringKey, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(SanctuaryFont.roundedCaption(10))
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(value)
                .font(SanctuaryFont.roundedMetric(20))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.26), lineWidth: 1)
        )
    }
}
