internal import SwiftUI

/// Immersive single-pose timer that opens from **Start Standard Practice**.
/// Large animated pose, step-synced coaching copy, and a completion beat —
/// without the camera coach.
struct StandardPosePracticeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppState.self) private var app
    @Environment(YogaAudioEngine.self) private var audioEngine

    let pose: YogaPose

    @State private var progress: Double = 0
    @State private var isPlaying = false
    @State private var practiceTask: Task<Void, Never>?
    @State private var pulseOrb = false
    @State private var appear = false
    @State private var finished = false
    @State private var logged = false
    @State private var showLeaveConfirm = false
    @State private var isDiscarding = false
    @State private var wasPlayingBeforeLeavePrompt = true
    @State private var showAudioMixer = false
    @State private var stepIndex = 0
    @State private var keepAwakeToken: UUID?
    @State private var backgroundTimestamp: Date?

    private let palette = SanctuaryPalette.night

    private var holdSeconds: Int { max(1, pose.holdSeconds) }

    private var elapsedSeconds: Int { Int(progress * Double(holdSeconds)) }

    private var currentStep: String {
        guard !pose.instructions.isEmpty else { return L("Hold the pose and breathe steadily.") }
        return pose.instructions[min(stepIndex, pose.instructions.count - 1)]
    }

    var body: some View {
        ZStack {
            SanctuaryBackdropView(animate: isPlaying && !reduceMotion, paletteOverride: .night)

            if finished {
                StandardPoseCompletionView(pose: pose, elapsedSeconds: elapsedSeconds) {
                    HapticsManager.shared.playSuccess()
                    dismiss()
                    AppReviewManager.shared.requestReviewIfPending()
                }
                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            } else {
                practiceContent
                    .opacity(appear ? 1 : 0)
                    .scaleEffect(appear ? 1 : (reduceMotion ? 1 : 0.96))
            }
        }
        .onAppear {
            startEntrance()
            startPractice()
            PracticeKeepAwakeManager.shared.setActive(isPlaying && !finished, token: &keepAwakeToken)
            audioEngine.playSFX(.bowlStart)
            VoiceCoach.shared.speak(
                cue: .pose(pose.key),
                fallbackText: pose.instructions.first ?? pose.name,
                force: true
            )
        }
        .onChange(of: isPlaying) { _, playing in
            if !playing {
                VoiceCoach.shared.stopSpeech()
            }
            PracticeKeepAwakeManager.shared.setActive(playing && !finished, token: &keepAwakeToken)
        }
        .onChange(of: finished) { _, isFinished in
            PracticeKeepAwakeManager.shared.setActive(isPlaying && !isFinished, token: &keepAwakeToken)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                if isPlaying, !finished {
                    backgroundTimestamp = Date()
                }
                PracticeKeepAwakeManager.shared.end(keepAwakeToken)
                keepAwakeToken = nil
            } else if newPhase == .active {
                if let bg = backgroundTimestamp {
                    backgroundTimestamp = nil
                    let delta = Date().timeIntervalSince(bg)
                    if delta > 0.3, isPlaying, !finished {
                        progress = min(1, progress + delta / Double(holdSeconds))
                        syncStep()
                        if progress >= 1 {
                            completePractice(fullHold: true)
                        }
                    }
                }
                PracticeKeepAwakeManager.shared.setActive(isPlaying && !finished, token: &keepAwakeToken)
            }
        }
        .onDisappear {
            stopTimer()
            PracticeKeepAwakeManager.shared.end(keepAwakeToken)
            keepAwakeToken = nil
            VoiceCoach.shared.stopSpeech()
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .confirmationDialog("Leave Session?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                isDiscarding = true
                stopTimer()
                VoiceCoach.shared.stopSpeech()
                dismiss()
            }
            Button("Keep Training", role: .cancel) {
                isPlaying = wasPlayingBeforeLeavePrompt
            }
        } message: {
            Text("Are you sure you want to discard this session?")
        }
        .onChange(of: showLeaveConfirm) { _, isShowing in
            guard !isDiscarding else { return }
            if !isShowing && !finished && !isPlaying && wasPlayingBeforeLeavePrompt {
                isPlaying = true
            }
        }
        .preferredColorScheme(.dark)
    }

    private var practiceContent: some View {
        VStack(spacing: 22) {
            headerBar
            Spacer(minLength: 8)
            StandardPoseDialView(
                pose: pose,
                progress: progress,
                pulseOrb: pulseOrb,
                elapsedSeconds: elapsedSeconds,
                holdSeconds: holdSeconds
            )
            StandardPoseStepCard(
                pose: pose,
                stepIndex: stepIndex,
                currentStep: currentStep
            )
            Spacer(minLength: 8)
            actionControls
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    private var headerBar: some View {
        StandardPoseHeaderBar(
            pose: pose,
            onClose: {
                HapticsManager.shared.playLightImpact()
                if progress > 0.02 && !finished {
                    wasPlayingBeforeLeavePrompt = isPlaying
                    isPlaying = false
                    VoiceCoach.shared.stopSpeech()
                    showLeaveConfirm = true
                } else {
                    stopTimer()
                    dismiss()
                }
            },
            onOpenMixer: {
                HapticsManager.shared.playLightImpact()
                showAudioMixer = true
            }
        )
    }

    private var actionControls: some View {
        HStack(spacing: 14) {
            Button {
                isPlaying.toggle()
                HapticsManager.shared.playLightImpact()
            } label: {
                Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .sanctuaryGlass(cornerRadius: 26, paletteOverride: .night)
            }
            .buttonStyle(.tactile)

            Button { finishEarly() } label: {
                Text("Finish")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(
                        LinearGradient(
                            colors: [palette.primaryAccent, palette.secondaryAccent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Capsule()
                    )
                    .shadow(color: palette.primaryAccent.opacity(0.35), radius: 8, y: 3)
            }
            .buttonStyle(.tactile)
        }
    }

    // MARK: - Timer

    private func startEntrance() {
        if reduceMotion {
            appear = true
            pulseOrb = true
            return
        }
        withAnimation(.easeOut(duration: 0.45)) { appear = true }
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { pulseOrb = true }
    }

    private func startPractice() {
        isPlaying = true
        progress = 0
        stepIndex = 0
        finished = false
        logged = false
        stopTimer()
        practiceTask = Task { @MainActor in
            while (try? await Task.sleep(for: .milliseconds(100))) != nil {
                guard isPlaying, !finished else { continue }
                progress = min(1, progress + 0.1 / Double(holdSeconds))
                syncStep()
                if progress >= 1 {
                    completePractice(fullHold: true)
                    break
                }
            }
        }
    }

    private func syncStep() {
        let count = max(1, pose.instructions.count)
        let next = min(count - 1, Int(progress * Double(count)))
        guard next != stepIndex else { return }
        if reduceMotion { stepIndex = next } else { withAnimation { stepIndex = next } }
        HapticsManager.shared.playLightImpact()
    }

    private func finishEarly() {
        guard progress >= 0.15 || elapsedSeconds >= 3 else {
            stopTimer()
            dismiss()
            return
        }
        completePractice(fullHold: false)
    }

    private func completePractice(fullHold: Bool) {
        stopTimer()
        isPlaying = false
        if fullHold { progress = 1 }
        syncStep()

        if !logged {
            logged = true
            let seconds = max(1, elapsedSeconds)
            let minutes = max(1, Int(ceil(Double(seconds) / 60.0)))
            app.completeSession(minutes: minutes, poseKey: pose.key)
            audioEngine.playSFX(fullHold ? .holdComplete : .sessionComplete)
            VoiceCoach.shared.speak(
                cue: fullHold ? .holdComplete : .sessionComplete,
                fallbackText: fullHold ? L("camera.hold_complete") : L("Pose Complete"),
                force: true
            )
            HapticsManager.shared.playSuccess()
        }

        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.85)) {
            finished = true
        }
    }

    private func stopTimer() {
        practiceTask?.cancel()
        practiceTask = nil
    }
}

#Preview {
    StandardPosePracticeView(pose: YogaLibrary.poses[0])
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
