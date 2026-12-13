internal import SwiftUI

struct OnboardingFlowView: View {
    @Environment(AppState.self) private var app
    @State private var step = 0
    @State private var experienceLevel = "onb.level.beginner"
    @State private var mainGoal = "onb.goal.flexibility"
    @State private var focusAreas: Set<String> = []
    @State private var weeklyTarget = 3
    @State private var preferredTime = "onb.time.morning"
    @State private var sessionLength = 10
    // New profile initialization states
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
        ZStack {
            AnimatedGradientBackground(animate: $animateBackground)
            VStack(spacing: 20) {
                // Top Progress tracker
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(LinearGradient(colors: [.mint, .teal], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * CGFloat(step) / CGFloat(lastStep))
                            .shadow(color: .mint.opacity(0.3), radius: 4)
                    }
                }
                .frame(height: 6)
                .padding(.top, 20)
                .padding(.horizontal)
                Spacer()
                // Frosted card container with Glassmorphism 2.0 & double shadows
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
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity).combined(with: .scale(scale: 0.92)),
                        removal: .move(edge: .leading).combined(with: .opacity).combined(with: .scale(scale: 0.92))
                    ))
                }
                .padding(26)
                .background(
                    RoundedRectangle(cornerRadius: 32)
                        .fill(.ultraThinMaterial)
                )
                .background(
                    RoundedRectangle(cornerRadius: 32)
                        .fill(LinearGradient(colors: [.white.opacity(0.03), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 32)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.22), .white.opacity(0.02), .mint.opacity(0.15), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
                .shadow(color: .black.opacity(0.35), radius: 20, x: 0, y: 12)
                .shadow(color: .mint.opacity(0.06), radius: 30, x: 0, y: -10)
                .padding(.horizontal)
                Spacer()
                // Control Button
                if step != 8 {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                            if step == 7 {
                                // Save profile details to state/app before generation
                                let trimmed = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                let finalName = trimmed.isEmpty ? L("Yogi") : nameInput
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
                    } label: {
                        Text(step == lastStep ? "Begin" : "Next")
                            .font(.headline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.mint, in: Capsule())
                            .foregroundStyle(.black)
                            .shadow(color: Color.mint.opacity(0.3), radius: 10, y: 5)
                    }
                    .buttonStyle(.tactile)
                    .padding(.horizontal)
                    .padding(.bottom, 30)
                } else {
                    // Empty bottom padding during loading animation to keep layout stable
                    Color.clear
                        .frame(height: 78)
                        .padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            animateBackground = true
        }
        .onDisappear {
            timerTask?.cancel()
            timerTask = nil
        }
    }

    private func startPlanGeneration() {
        generatingProgress = 0.0
        generatingStatusIndex = 0
        timerTask?.cancel()
        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { break }
                if generatingStatusIndex < 5 {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        generatingProgress += 0.167
                        generatingStatusIndex += 1
                        HapticsManager.shared.playLightImpact()
                    }
                } else {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        generatingProgress = 1.0
                    }
                    HapticsManager.shared.playSuccess()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                        step += 1
                    }
                    timerTask = nil
                    break
                }
            }
        }
    }
}
