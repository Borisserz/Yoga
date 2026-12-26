internal import SwiftUI

/// Clean pose illustration stage replacing the cyberpunk scanning radar.
struct AIPoseHologramRadarSection: View {
    let pose: YogaPose
    let palette: SanctuaryPalette

    init(
        pose: YogaPose,
        palette: SanctuaryPalette = .day,
        scanAnimation: Bool = false,
        rotateScanner: Bool = false,
        reduceMotion: Bool = false
    ) {
        self.pose = pose
        self.palette = palette
    }

    var body: some View {
        VStack(spacing: 14) {
            AnimatedPoseView(pose: pose, size: 152)
                .padding(.top, 4)

            VStack(spacing: 4) {
                Text(pose.name)
                    .font(.title2.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)

                Text(pose.sanskrit)
                    .font(.subheadline.italic())
                    .foregroundStyle(palette.textSecondary)

                Text("\(L("%lld sec", pose.holdSeconds)) · \(pose.focus)")
                    .font(.system(.footnote, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.top, 2)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }
}

/// Clean vertical grouped insights replacing the 4-dot page carousel.
struct AIPoseAnalysisCarousel: View {
    let pose: YogaPose
    let aiData: AIPoseAnalysisData
    let categoryData: AICategoryAnalysisData
    let palette: SanctuaryPalette

    init(
        pose: YogaPose,
        aiData: AIPoseAnalysisData,
        categoryData: AICategoryAnalysisData,
        palette: SanctuaryPalette = .day
    ) {
        self.pose = pose
        self.aiData = aiData
        self.categoryData = categoryData
        self.palette = palette
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            insightBlock(
                title: "Technique",
                systemImage: "figure.yoga",
                accent: palette.primaryAccent,
                text: aiData.technique
            )

            Divider().overlay(palette.border)

            insightBlock(
                title: "Pro Tip",
                systemImage: "lightbulb",
                accent: palette.streakFlame,
                text: aiData.aiTip
            )

            Divider().overlay(palette.border)

            benefitsAndRisksBlock

            Divider().overlay(palette.border)

            insightBlock(
                title: L("Style: %@", pose.category.title),
                systemImage: "info.circle",
                accent: palette.calmIndigo,
                text: categoryData.description
            )
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func insightBlock(
        title: String,
        systemImage: String,
        accent: Color,
        text: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(LocalizedStringKey(title), systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)

            Text(text)
                .font(.subheadline)
                .foregroundStyle(palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 14)
    }

    private var benefitsAndRisksBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Benefits & Risks", systemImage: "checkmark.shield")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.primaryAccent)

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(aiData.pros.prefix(2), id: \.self) { item in
                        HStack(alignment: .top, spacing: 6) {
                            Text("·")
                                .font(.headline)
                                .foregroundStyle(palette.primaryAccent)
                            Text(item)
                                .font(.footnote)
                                .foregroundStyle(palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(aiData.cons.prefix(2), id: \.self) { item in
                        HStack(alignment: .top, spacing: 6) {
                            Text("·")
                                .font(.headline)
                                .foregroundStyle(palette.streakFlame)
                            Text(item)
                                .font(.footnote)
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 14)
    }
}
