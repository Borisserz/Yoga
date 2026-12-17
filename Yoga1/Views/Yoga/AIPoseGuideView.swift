internal import SwiftUI

struct AIPoseGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let onStartCamera: (() -> Void)?
    let onStartPractice: (() -> Void)?

    @State private var scanAnimation = false
    @State private var rotateScanner = false
    @State private var appearAnimation = false

    private let palette = SanctuaryPalette.night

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
        ZStack {
            SanctuaryBackdropView(animate: !reduceMotion, paletteOverride: .night)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    headerSection
                    AIPoseHologramRadarSection(
                        pose: pose,
                        scanAnimation: scanAnimation,
                        rotateScanner: rotateScanner,
                        reduceMotion: reduceMotion
                    )
                    targetedMusclesSection
                    actionButtonsSection
                    practiceStepsSection
                    insightsSection
                }
                .padding(.horizontal)
            }
        }
        .opacity(appearAnimation ? 1.0 : 0.0)
        .onAppear {
            if reduceMotion {
                appearAnimation = true
                return
            }
            withAnimation(.easeOut(duration: 0.45)) {
                appearAnimation = true
            }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                scanAnimation = true
            }
            withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
                rotateScanner = true
            }
        }
        .preferredColorScheme(.dark)
    }

    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text("POSE GUIDE")
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.primaryAccent)
                    .tracking(2.0)

                Text(pose.name)
                    .font(SanctuaryFont.serifTitle(26))
                    .foregroundStyle(palette.textPrimary)
                    .minimumScaleFactor(0.8)

                Text(pose.sanskrit)
                    .font(SanctuaryFont.serifSubtitle(13).italic())
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            Button {
                HapticsManager.shared.playLightImpact()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(L("Close"))
        }
        .padding(.top, 16)
    }

    private var targetedMusclesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Targeted Muscles")
                .font(SanctuaryFont.roundedCaption(12))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(aiData.targetedMuscles, id: \.self) { muscle in
                        Text(muscle)
                            .font(SanctuaryFont.roundedCaption(11))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .sanctuaryGlass(cornerRadius: 14, paletteOverride: .night)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionButtonsSection: some View {
        VStack(spacing: 10) {
            if let onStartCamera {
                Button {
                    HapticsManager.shared.playSuccess()
                    onStartCamera()
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 16, weight: .bold))
                        Text("Practice with Camera")
                            .font(SanctuaryFont.roundedTitle(15))
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [palette.primaryAccent, palette.secondaryAccent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(Capsule())
                    .shadow(color: palette.primaryAccent.opacity(0.35), radius: 10, y: 4)
                }
                .buttonStyle(.tactile)
            }

            if let onStartPractice {
                Button {
                    HapticsManager.shared.playLightImpact()
                    onStartPractice()
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 14))
                        Text("Start Standard Practice")
                            .font(SanctuaryFont.roundedTitle(15))
                    }
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .sanctuaryGlass(cornerRadius: 28, paletteOverride: .night)
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(.top, 4)
    }

    private var practiceStepsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "list.number")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.primaryAccent)
                Text("Practice Steps")
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(pose.instructions.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(index + 1)")
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 18, height: 18)
                            .background(palette.primaryAccent.opacity(0.14), in: Circle())

                        Text(step)
                            .font(SanctuaryFont.roundedBody(12))
                            .foregroundStyle(palette.textPrimary.opacity(0.85))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryGlass(cornerRadius: 20, paletteOverride: .night)
    }

    private var insightsSection: some View {
        let categoryData = YogaPoseAIContent.getCategoryAnalysis(for: pose.category)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "text.book.closed.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.primaryAccent)
                Text("Insights & Tips")
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(.horizontal, 4)

            AIPoseAnalysisCarousel(
                pose: pose,
                aiData: aiData,
                categoryData: categoryData
            )

            Text(L("wellness.disclaimer.short"))
                .font(SanctuaryFont.roundedBody(11))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .padding(.bottom, 24)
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
