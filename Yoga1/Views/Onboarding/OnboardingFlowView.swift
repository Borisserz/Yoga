internal import SwiftUI

/// Clean full-bleed Apple Welcome onboarding (zero floating glass box, zero fake 3-second plan loader).
struct OnboardingFlowView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var experienceLevel = "onb.level.beginner"
    @State private var mainGoal = "onb.goal.flexibility"
    @State private var focusAreas: Set<String> = []
    @State private var weeklyTarget = 3
    @State private var preferredTime = "onb.time.morning"
    @State private var sessionLength = 10
    @State private var nameInput = ""
    @State private var selectedAvatarIndex = 0

    // 0: Welcome, 1: Level, 2: Goal, 3: Focus, 4: Cadence, 5: Time, 6: Length, 7: Profile, 8: Summary (instant!)
    private let lastStep = 8

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if step > 0 {
                    Button {
                        handleBackAction()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Back"))
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }

                SanctuaryProgressBar(
                    progress: Double(step) / Double(lastStep),
                    tint: palette.primaryAccent,
                    trackColor: palette.subtleFill,
                    height: 4
                )

                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.top, 8)
            .padding(.horizontal, 12)

            ScrollView {
                OnboardingStepViews(
                    step: step,
                    experienceLevel: $experienceLevel,
                    mainGoal: $mainGoal,
                    focusAreas: $focusAreas,
                    weeklyTarget: $weeklyTarget,
                    preferredTime: $preferredTime,
                    sessionLength: $sessionLength,
                    nameInput: $nameInput,
                    selectedAvatarIndex: $selectedAvatarIndex,
                    generatingProgress: 1.0,
                    generatingStatusIndex: 5
                )
                .id(step)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            Button {
                handleNextAction()
            } label: {
                Text(step == lastStep ? "Begin" : "Next")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .background(palette.primaryAccent, in: Capsule())
                    .foregroundStyle(palette.onPrimaryAccent)
            }
            .buttonStyle(.tactile)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(palette.background.ignoresSafeArea())
    }

    private func handleBackAction() {
        guard step > 0 else { return }
        HapticsManager.shared.playLightImpact()
        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
            step -= 1
        }
    }

    private func handleNextAction() {
        HapticsManager.shared.playLightImpact()
        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
            if step == 7 {
                let trimmed = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                let finalName = trimmed.isEmpty ? L("Yogi") : trimmed
                app.updateProfile(name: finalName, avatarData: nil, avatarPresetIndex: selectedAvatarIndex)
                step = lastStep
                HapticsManager.shared.playSuccess()
            } else if step < lastStep {
                step += 1
            } else {
                app.completeOnboarding(
                    levelKey: experienceLevel,
                    goalKey: mainGoal,
                    focusAreas: Array(focusAreas),
                    weeklyTarget: weeklyTarget,
                    preferredTime: preferredTime,
                    sessionLength: sessionLength
                )
            }
        }
    }
}
