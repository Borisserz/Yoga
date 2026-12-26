internal import SwiftUI
import UIKit

/// Share sheet rendering a museum-grade opaque 9:16 Zen Share Card with the user's
/// 3D Living Sanctuary Island, practice metrics, and Balance Lotus summary for Stories or Messages.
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
    var peakAccuracy: Int? = nil

    @State private var rendered: Image?

    private var receiptCard: SessionReceiptCard {
        SessionReceiptCard(
            planTitle: planTitle,
            userName: app.displayName,
            completedPoseCount: completedPoseCount,
            awardedMinutes: awardedMinutes,
            earnedXP: earnedXP,
            streakDays: streakDays,
            stage: SanctuaryStage.stage(forXP: totalXP),
            peakAccuracy: peakAccuracy
        )
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 0)

                receiptCard
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(SanctuaryPalette.night.primaryAccent.opacity(0.28), lineWidth: 1.0)
                    )
                    .scaleEffect(0.68)
                    .frame(width: 360 * 0.68, height: 640 * 0.68)

                Spacer(minLength: 0)

                if let rendered {
                    ShareLink(
                        item: rendered,
                        preview: SharePreview(planTitle, image: rendered)
                    ) {
                        Label("Share Receipt", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(palette.primaryAccent, in: Capsule())
                            .foregroundStyle(palette.onPrimaryAccent)
                    }
                    .buttonStyle(.tactile)
                    .padding(.horizontal, 16)
                } else {
                    ProgressView()
                        .tint(palette.primaryAccent)
                }
            }
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background.ignoresSafeArea())
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Share Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(palette.primaryAccent)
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

/// Opaque 9:16 Zen Sanctuary Share Card featuring the user's growing 3D Island & metrics.
struct SessionReceiptCard: View {
    let planTitle: String
    let userName: String
    let completedPoseCount: Int
    let awardedMinutes: Int
    let earnedXP: Int
    let streakDays: Int
    let stage: SanctuaryStage
    var peakAccuracy: Int? = nil

    private let night = SanctuaryPalette.night

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x0B1311), Color(hex: 0x132620), Color(hex: 0x0D1815)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 18) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "figure.yoga")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(night.primaryAccent)
                        Text("Yoga Coach & Relax")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.76))
                    }
                    Spacer()
                    Text(
                        Date().formatted(
                            Date.FormatStyle(date: .abbreviated, time: .omitted)
                                .locale(AppLanguageManager.formattingLocale)
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.60))
                }

                Spacer(minLength: 4)

                // Hero 3D Growing Sanctuary Island
                if BundledAssetRegistry.hasImage(named: stage.assetName) {
                    Image(decorative: stage.assetName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 210, height: 210)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                        )
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(night.accentSurface)
                            .frame(width: 180, height: 180)
                        Image(systemName: stage.symbolName)
                            .font(.system(size: 54, weight: .semibold))
                            .foregroundStyle(night.primaryAccent)
                    }
                }

                VStack(spacing: 6) {
                    Text(L("Stage %lld of %lld", stage.rawValue, SanctuaryStage.allCases.count) + " · " + stage.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(night.primaryAccent)

                    Text(planTitle)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)

                    if !userName.isEmpty {
                        Text(userName)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.65))
                    }
                }

                // Clean 3-column metrics strip
                HStack(spacing: 0) {
                    metricCell(
                        title: "Practice",
                        value: L("%lld min", awardedMinutes),
                        tint: .white
                    )
                    Divider()
                        .overlay(Color.white.opacity(0.14))
                        .frame(height: 36)
                    metricCell(
                        title: "Streak",
                        value: L("%lld d", streakDays),
                        tint: night.streakFlame
                    )
                    Divider()
                        .overlay(Color.white.opacity(0.14))
                        .frame(height: 36)
                    if let peakAccuracy, peakAccuracy > 0 {
                        metricCell(
                            title: "AI Form",
                            value: "\(peakAccuracy)%",
                            tint: night.primaryAccent
                        )
                    } else {
                        metricCell(
                            title: "XP Earned",
                            value: "+\(earnedXP)",
                            tint: night.primaryAccent
                        )
                    }
                }
                .padding(.vertical, 14)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                )

                HStack(spacing: 8) {
                    Circle()
                        .fill(night.primaryAccent)
                        .frame(width: 7, height: 7)
                    Text(L("%lld poses completed", completedPoseCount))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.75))
                }

                Spacer(minLength: 4)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 32)
        }
        .frame(width: 360, height: 640)
    }

    private func metricCell(title: LocalizedStringKey, value: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.60))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}
