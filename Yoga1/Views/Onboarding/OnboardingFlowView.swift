internal import SwiftUI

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
    @State private var generatingProgress = 0.0
    @State private var generatingStatusIndex = 0
    @State private var timerTask: Task<Void, Never>?
    // 0: Welcome, 1: Level, 2: Goal, 3: Focus, 4: Cadence, 5: Time, 6: Length, 7: Profile, 8: Generating, 9: Summary
    private let lastStep = 9
    @State private var animateBackground = false

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)

            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    if step > 0 && step != 8 {
                        Button {
                            handleBackAction()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                                .frame(width: 34, height: 34)
                                .background(palette.elevatedSurface.opacity(0.85), in: Circle())
                                .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                        }
                        .buttonStyle(.tactile)
                        .accessibilityLabel(Text("Back"))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(palette.border)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [palette.primaryAccent, palette.secondaryAccent],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * CGFloat(step) / CGFloat(lastStep))
                        }
                    }
                    .frame(height: 6)
                }
                .padding(.top, 16)
                .padding(.horizontal)

                ScrollView(showsIndicators: false) {
                    VStack {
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
                            generatingProgress: generatingProgress,
                            generatingStatusIndex: generatingStatusIndex
                        )
                        .id(step)
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity).combined(with: .scale(scale: 0.94)),
                                    removal: .move(edge: .leading).combined(with: .opacity).combined(with: .scale(scale: 0.94))
                                )
                        )
                    }
                    .padding(24)
                    .sanctuaryGlass(cornerRadius: 32)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }
                .scrollBounceBehavior(.basedOnSize)

                if step != 8 {
                    Button {
                        handleNextAction()
                    } label: {
                        Text(step == lastStep ? "Begin" : "Next")
                            .font(SanctuaryFont.roundedTitle(16))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(palette.primaryAccent, in: Capsule())
                            .foregroundStyle(activeForeground)
                            .shadow(color: palette.primaryAccent.opacity(0.30), radius: 10, y: 5)
                    }
                    .buttonStyle(.tactile)
                    .padding(.horizontal)
                    .padding(.bottom, 30)
                } else {
                    Color.clear
                        .frame(height: 78)
                        .padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            animateBackground = !reduceMotion
        }
        .onDisappear {
            timerTask?.cancel()
            timerTask = nil
        }
    }

    private func handleBackAction() {
        guard step > 0, step != 8 else { return }
        HapticsManager.shared.playLightImpact()
        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75)
        withAnimation(anim) {
            if step == 9 {
                step = 7
            } else {
                step -= 1
            }
        }
    }

    private func handleNextAction() {
        HapticsManager.shared.playLightImpact()
        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75)

        withAnimation(anim) {
            if step == 7 {
                let trimmed = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                let finalName = trimmed.isEmpty ? L("Yogi") : trimmed
                app.updateProfile(name: finalName, avatarData: nil, avatarPresetIndex: selectedAvatarIndex)
                step += 1
                startPlanGeneration()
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

    private func startPlanGeneration() {
        generatingProgress = 0.0
        generatingStatusIndex = 0
        timerTask?.cancel()
        let anim: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.4)
        let stepAnim: Animation? = reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75)

        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { break }
                if generatingStatusIndex < 5 {
                    withAnimation(anim) {
                        generatingProgress += 0.167
                        generatingStatusIndex += 1
                        HapticsManager.shared.playLightImpact()
                    }
                } else {
                    withAnimation(anim) {
                        generatingProgress = 1.0
                    }
                    HapticsManager.shared.playSuccess()
                    withAnimation(stepAnim) {
                        step += 1
                    }
                    timerTask = nil
                    break
                }
            }
        }
    }
}
