internal import SwiftUI

/// Native adaptive Pose Guide sheet showcasing authentic pose artwork without forced dark mode or radar gimmicks.
struct AIPoseGuideView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let pose: YogaPose
    let onStartCamera: (() -> Void)?
    let onStartPractice: (() -> Void)?

    init(
        pose: YogaPose,
        onStartCamera: (() -> Void)? = nil,
        onStartPractice: (() -> Void)? = nil
    ) {
        self.pose = pose
        self.onStartCamera = onStartCamera
        self.onStartPractice = onStartPractice
    }

    private var aiData: AIPoseAnalysisData {
        YogaPoseAIContent.getAnalysis(for: pose.key)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    AIPoseHologramRadarSection(pose: pose, palette: palette)
                    PoseAudioGuideCard(pose: pose, palette: palette)
                    actionButtonsSection(palette: palette)
                    practiceStepsSection(palette: palette)
                    targetedMusclesSection(palette: palette)
                    insightsSection(palette: palette)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle(pose.name)
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear {
                PoseAudioGuidePlayer.shared.stop()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Done")) {
                        HapticsManager.shared.playLightImpact()
                        PoseAudioGuidePlayer.shared.stop()
                        dismiss()
                    }
                    .tint(palette.primaryAccent)
                }
            }
        }
    }

    private func targetedMusclesSection(palette: SanctuaryPalette) -> some View {
        let highlightedSlugs = YogaAnatomyData.highlightedSlugs(for: pose, targetedMuscles: aiData.targetedMuscles)
        let intensities = Dictionary(uniqueKeysWithValues: highlightedSlugs.map { ($0, 0.90) })
        let prefersBack = YogaAnatomyData.prefersBackView(for: highlightedSlugs)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Targeted Muscles")
                    .font(SanctuaryFont.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("Swipe to rotate · Tap any muscle")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }

            YogaAnatomicalBodyView(
                muscleIntensities: intensities,
                palette: palette,
                height: 276,
                initialShowBack: prefersBack,
                showGenderToggle: true
            )

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(aiData.targetedMuscles, id: \.self) { muscle in
                        Text(muscle)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.primaryAccent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(palette.accentSurface, in: Capsule())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func actionButtonsSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 10) {
            if let onStartCamera {
                Button {
                    HapticsManager.shared.playSuccess()
                    PoseAudioGuidePlayer.shared.stop()
                    onStartCamera()
                    dismiss()
                } label: {
                    Label("Practice with Camera", systemImage: "camera.viewfinder")
                        .font(.headline)
                        .foregroundStyle(palette.onPrimaryAccent)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 50)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            if let onStartPractice {
                Button {
                    HapticsManager.shared.playLightImpact()
                    PoseAudioGuidePlayer.shared.stop()
                    onStartPractice()
                    dismiss()
                } label: {
                    Label("Start Standard Practice", systemImage: "play.fill")
                        .font(.headline)
                        .foregroundStyle(palette.primaryAccent)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 50)
                        .background(palette.accentSurface, in: Capsule())
                }
                .buttonStyle(.tactile)
            }
        }
    }

    private func practiceStepsSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How to Do This Pose")
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)

            Text(aiData.technique)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Divider()
                .overlay(palette.border)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(pose.instructions.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 20, alignment: .leading)
                            .padding(.top, 2)

                        Text(step)
                            .font(.subheadline)
                            .foregroundStyle(palette.textPrimary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 10)

                    if index < pose.instructions.count - 1 {
                        Divider()
                            .overlay(palette.border)
                            .padding(.leading, 32)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func insightsSection(palette: SanctuaryPalette) -> some View {
        let categoryData = YogaPoseAIContent.getCategoryAnalysis(for: pose.category)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Insights & Tips")
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 2)

            AIPoseAnalysisCarousel(
                pose: pose,
                aiData: aiData,
                categoryData: categoryData,
                palette: palette
            )

            Text(L("wellness.disclaimer.short"))
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }
}

#Preview {
    AIPoseGuideView(
        pose: YogaLibrary.poses[0],
        onStartCamera: {},
        onStartPractice: {}
    )
    .environment(ThemeManager.shared)
}
