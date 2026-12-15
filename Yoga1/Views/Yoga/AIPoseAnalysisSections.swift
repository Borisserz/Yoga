internal import SwiftUI

struct AIPoseHologramRadarSection: View {
    let pose: YogaPose
    let scanAnimation: Bool
    let rotateScanner: Bool
    let reduceMotion: Bool

    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(palette.border.opacity(0.4), lineWidth: 1)
                    .frame(width: 120, height: 120)
                Circle()
                    .stroke(palette.border.opacity(0.6), lineWidth: 1.5)
                    .frame(width: 95, height: 95)
                Circle()
                    .stroke(palette.border, lineWidth: 2)
                    .frame(width: 70, height: 70)

                Circle()
                    .trim(from: 0, to: 0.6)
                    .stroke(
                        LinearGradient(colors: pose.gradient, startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [6, 10])
                    )
                    .frame(width: 108, height: 108)
                    .rotationEffect(.degrees(rotateScanner && !reduceMotion ? 360 : 0))

                Circle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(
                                colors: [pose.gradient.first?.opacity(0.22) ?? palette.primaryAccent.opacity(0.22), .clear]
                            ),
                            center: .center,
                            startRadius: 0,
                            endRadius: 54
                        )
                    )
                    .frame(width: 108, height: 108)
                    .scaleEffect(scanAnimation && !reduceMotion ? 1.05 : 0.9)

                if !reduceMotion {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, pose.gradient.first?.opacity(0.45) ?? palette.primaryAccent, .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 2)
                        .offset(y: scanAnimation ? 48 : -48)
                        .blur(radius: 0.8)
                }

                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: pose.gradient.map { $0.opacity(0.22) },
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 56, height: 56)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: pose.gradient.map { $0.opacity(0.6) },
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.2
                                )
                        )
                        .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 10)

                    AnimatedPoseView(pose: pose, size: 56)
                }
            }
            .frame(height: 120)

            HStack(spacing: 4) {
                Image(systemName: "book.fill")
                    .font(.system(size: 8, weight: .bold))
                Text(L("guide.badge"))
                    .font(SanctuaryFont.roundedCaption(9))
            }
            .foregroundStyle(palette.primaryAccent)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(palette.primaryAccent.opacity(0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(palette.primaryAccent.opacity(0.28), lineWidth: 1))
        }
    }
}

struct AIPoseAnalysisCarousel: View {
    let pose: YogaPose
    let aiData: AIPoseAnalysisData
    let categoryData: AICategoryAnalysisData

    private let palette = SanctuaryPalette.night

    var body: some View {
        TabView {
            techniqueCard
            proTipCard
            benefitsAndRisksCard
            categoryStyleCard
        }
        .frame(height: 168)
        .tabViewStyle(.page(indexDisplayMode: .always))
    }

    private var techniqueCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "figure.yoga")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.primaryAccent)
                Text("Technique")
                    .font(SanctuaryFont.roundedTitle(13))
                    .foregroundStyle(palette.textPrimary)
            }

            Text(aiData.technique)
                .font(SanctuaryFont.roundedBody(12))
                .foregroundStyle(palette.textPrimary.opacity(0.85))
                .lineSpacing(3)
                .lineLimit(5)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sanctuaryGlass(cornerRadius: 18, paletteOverride: .night)
        .padding(.horizontal, 4)
    }

    private var proTipCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondaryAccent)
                Text("Pro Tip")
                    .font(SanctuaryFont.roundedTitle(13))
                    .foregroundStyle(palette.textPrimary)
            }

            Text(aiData.aiTip)
                .font(SanctuaryFont.roundedBody(12).italic())
                .foregroundStyle(palette.secondaryAccent.opacity(0.95))
                .lineSpacing(3)
                .lineLimit(5)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sanctuaryGlass(cornerRadius: 18, tint: palette.secondaryAccent.opacity(0.10), paletteOverride: .night)
        .padding(.horizontal, 4)
    }

    private var benefitsAndRisksCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.primaryAccent)
                Text("Benefits & Risks")
                    .font(SanctuaryFont.roundedTitle(13))
                    .foregroundStyle(palette.textPrimary)
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(aiData.pros.prefix(2), id: \.self) { item in
                        HStack(alignment: .top, spacing: 4) {
                            Text("•")
                                .foregroundStyle(palette.primaryAccent)
                            Text(item)
                                .font(SanctuaryFont.roundedBody(10))
                                .foregroundStyle(palette.textPrimary.opacity(0.8))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(aiData.cons.prefix(2), id: \.self) { item in
                        HStack(alignment: .top, spacing: 4) {
                            Text("•")
                                .foregroundStyle(palette.secondaryAccent)
                            Text(item)
                                .font(SanctuaryFont.roundedBody(10))
                                .foregroundStyle(palette.textPrimary.opacity(0.8))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sanctuaryGlass(cornerRadius: 18, paletteOverride: .night)
        .padding(.horizontal, 4)
    }

    private var categoryStyleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(pose.category.tint)
                Text(L("Style: %@", pose.category.title))
                    .font(SanctuaryFont.roundedTitle(13))
                    .foregroundStyle(palette.textPrimary)
            }

            Text(categoryData.description)
                .font(SanctuaryFont.roundedBody(12))
                .foregroundStyle(palette.textPrimary.opacity(0.85))
                .lineSpacing(3)
                .lineLimit(5)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sanctuaryGlass(cornerRadius: 18, tint: pose.category.tint.opacity(0.10), paletteOverride: .night)
        .padding(.horizontal, 4)
    }
}
