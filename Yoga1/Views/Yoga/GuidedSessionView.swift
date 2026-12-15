internal import SwiftUI

/// Runs an adaptive `DailyPlan` as a guided, auto-advancing flow with a hold
/// timer per pose, a 5-second pose prep transition between poses, optional AI
/// camera per pose, and a completion summary that logs only practiced time.
struct GuidedSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @Environment(YogaAudioEngine.self) private var audioEngine

    let plan: DailyPlan
    var onFinished: ((Int, Int) -> Void)?

    @State private var index = 0
    @State private var progress: Double = 0
    @State private var isPlaying = true
    @State private var timerTask: Task<Void, Never>?
    @State private var pendingPoseCueTask: Task<Void, Never>?
    @State private var cameraLaunch: GuidedCameraLaunch?
    @State private var showAudioMixer = false
    @State private var finished = false
    @State private var logged = false
    @State private var pulseOrb = false
    @State private var creditedSeconds: Double = 0
    @State private var practiceElapsedSeconds: Double = 0
    @State private var completedPoseCount = 0
    @State private var awardedMinutes = 0
    @State private var showLeaveConfirm = false
    @State private var showEmptyPracticeAlert = false
    @State private var liveActivityToken: UUID?
    @State private var prepSecondsRemaining: Int = 0
    @State private var prepSubsecondAccum: Double = 0
    @State private var earnedXPForCompletion: Int = 0
    @State private var previousStageForCompletion: SanctuaryStage = .seedling

    init(plan: DailyPlan, onFinished: ((Int, Int) -> Void)? = nil) {
        self.plan = plan
        self.onFinished = onFinished
    }

    private var current: YogaPose? {
        plan.poses.indices.contains(index) ? plan.poses[index] : nil
    }

    private var sessionInProgress: Bool {
        !finished && (index > 0 || progress > 0.02 || practiceElapsedSeconds > 0)
    }

    private var projectedCreditedSeconds: Double {
        guard let pose = current, !finished else { return creditedSeconds }
        let hold = Double(max(1, pose.holdSeconds))
        let currentCredit = progress >= 0.98 ? hold : min(1, max(0, progress)) * hold
        return creditedSeconds + currentCredit
    }

    private var hasMeaningfulPractice: Bool {
        projectedCreditedSeconds >= 30 || practiceElapsedSeconds >= 30
    }

    var body: some View {
        ZStack {
            SanctuaryBackdropView(animate: isPlaying && !reduceMotion, paletteOverride: .night)

            if finished {
                GuidedSessionCompletionCard(
                    plan: plan,
                    completedPoseCount: completedPoseCount,
                    awardedMinutes: awardedMinutes,
                    streakDays: app.streakDays,
                    earnedXP: earnedXPForCompletion,
                    totalXP: app.totalXP,
                    previousStage: previousStageForCompletion,
                    onDone: { dismiss() }
                )
                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            } else if let pose = current {
                practiceContent(for: pose)
            } else {
                GuidedSessionEmptyStateView { dismiss() }
            }
        }
        .onAppear {
            guard let pose = current else { return }
            startTimer()
            startLiveActivity()
            audioEngine.playSFX(.bowlStart)
            speakPoseCue(pose)
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) { pulseOrb = true }
            }
        }
        .onDisappear {
            stopTimer()
            VoiceCoach.shared.stopSpeech()
            if cameraLaunch == nil {
                LiveActivityManager.shared.end(token: liveActivityToken)
                liveActivityToken = nil
            }
        }
        .onChange(of: isPlaying) { _, _ in syncLiveActivity() }
        .onChange(of: cameraLaunch) { oldLaunch, launch in
            if launch != nil {
                isPlaying = false
                pendingPoseCueTask?.cancel()
                VoiceCoach.shared.stopSpeech()
                syncLiveActivity()
            } else if oldLaunch != nil, !finished {
                startLiveActivity()
            }
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .fullScreenCover(item: $cameraLaunch) { launch in
            switch launch {
            case .singlePose(let pose): AICameraSessionView(poseKey: pose.key)
            case .flow(let poses, let title): AICameraSessionView(flowPoses: poses, flowTitle: title)
            }
        }
        .confirmationDialog("Leave Session?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                stopTimer()
                VoiceCoach.shared.stopSpeech()
                LiveActivityManager.shared.end(token: liveActivityToken)
                liveActivityToken = nil
                dismiss()
            }
            Button("Keep Training", role: .cancel) {}
        } message: {
            Text("Are you sure you want to discard this session?")
        }
        .alert("Empty Practice", isPresented: $showEmptyPracticeAlert) {
            Button("Continue", role: .cancel) {}
        } message: {
            Text("Hold at least one pose before finishing. Skipping early won't count as a full session.")
        }
    }

    private func practiceContent(for pose: YogaPose) -> some View {
        let isPrepping = prepSecondsRemaining > 0
        let dialTransition: AnyTransition = reduceMotion
            ? .opacity
            : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity))

        return VStack(spacing: 22) {
            GuidedPoseHeaderBar(
                poseNumber: index + 1,
                totalPoses: plan.poses.count,
                onClose: {
                    HapticsManager.shared.playLightImpact()
                    if sessionInProgress { showLeaveConfirm = true } else { dismiss() }
                },
                onOpenMixer: {
                    HapticsManager.shared.playLightImpact()
                    showAudioMixer = true
                }
            )
            GuidedPoseProgressTrack(poseNumber: index + 1, totalPoses: plan.poses.count, gradient: pose.gradient)

            ZStack {
                VStack(spacing: 22) {
                    Spacer(minLength: 0)
                    GuidedPoseDialView(pose: pose, progress: progress, pulseOrb: pulseOrb)
                        .id("\(index)-\(pose.key)")
                        .transition(dialTransition)
                        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85), value: index)

                    if let first = pose.instructions.first { GuidedPoseInstructionCard(text: first) }
                    Spacer(minLength: 0)
                }
                .opacity(isPrepping ? 0.15 : 1.0)
                .blur(radius: isPrepping ? 6 : 0)
                .allowsHitTesting(!isPrepping)
                .accessibilityHidden(isPrepping)

                if isPrepping {
                    GuidedPosePrepCard(pose: pose, secondsRemaining: prepSecondsRemaining, onSkipPrep: skipPrep)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.95).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: isPrepping)

            GuidedSessionControlsView(
                isPlaying: isPlaying,
                isLastPose: index == plan.poses.count - 1,
                hasMultiplePoses: plan.poses.count > 1,
                onTogglePlay: { isPlaying.toggle(); HapticsManager.shared.playLightImpact() },
                onOpenCamera: {
                    if let pose = current { cameraLaunch = .singlePose(pose) }
                    HapticsManager.shared.playLightImpact()
                },
                onOpenCameraFlow: {
                    let remaining = Array(plan.poses.dropFirst(index))
                    cameraLaunch = .flow(poses: remaining.isEmpty ? plan.poses : remaining, title: plan.title)
                    HapticsManager.shared.playLightImpact()
                },
                onAdvance: requestAdvance
            )
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }
}

// MARK: - Timer / flow

private extension GuidedSessionView {
    func startTimer() {
        stopTimer()
        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, isPlaying, !finished, let pose = current else { continue }
                if prepSecondsRemaining > 0 {
                    tickPrepCountdown()
                } else {
                    practiceElapsedSeconds += 0.1
                    let step = 0.1 / Double(max(1, pose.holdSeconds))
                    if reduceMotion {
                        progress += step
                    } else {
                        withAnimation(.linear(duration: 0.1)) { progress += step }
                    }
                    if progress >= 1 { advance(poseFullyHeld: true) } else { syncLiveActivity() }
                }
            }
        }
    }

    func tickPrepCountdown() {
        prepSubsecondAccum += 0.1
        guard prepSubsecondAccum >= 0.999 else { return }
        prepSubsecondAccum = 0
        prepSecondsRemaining = max(0, prepSecondsRemaining - 1)
        if (1...3).contains(prepSecondsRemaining) {
            HapticsManager.shared.playLightImpact()
            if prepSecondsRemaining == 3 { audioEngine.playSFX(.woodChime) }
        } else if prepSecondsRemaining == 0 {
            HapticsManager.shared.playLightImpact()
            syncLiveActivity()
        }
    }

    func skipPrep() {
        prepSecondsRemaining = 0
        prepSubsecondAccum = 0
        syncLiveActivity()
    }

    func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = nil
    }

    func speakPoseCue(_ pose: YogaPose) {
        VoiceCoach.shared.speak(cue: .pose(pose.key), fallbackText: pose.instructions.first ?? pose.name, force: true)
    }

    func scheduleNextPoseCue(_ pose: YogaPose) {
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1850))
            guard !Task.isCancelled, !finished, isPlaying, cameraLaunch == nil else { return }
            speakPoseCue(pose)
        }
    }

    func requestAdvance() {
        let isLast = index >= plan.poses.count - 1
        if isLast && !hasMeaningfulPractice {
            showEmptyPracticeAlert = true
            HapticsManager.shared.playLightImpact()
            return
        }
        advance(poseFullyHeld: false)
    }

    func advance(poseFullyHeld: Bool = false) {
        guard !finished, !logged else { return }
        let wasFullyHeld = poseFullyHeld || progress >= 0.98
        HapticsManager.shared.playLightImpact()
        creditCurrentPose(fullyHeld: wasFullyHeld)
        if index < plan.poses.count - 1 {
            let nextIndex = index + 1
            index = nextIndex
            progress = 0
            if GuidedPrepLogic.shouldEnterPrep(nextIndex: nextIndex, totalPoses: plan.poses.count) {
                prepSecondsRemaining = GuidedPrepLogic.defaultPrepSeconds
                prepSubsecondAccum = 0
            } else {
                prepSecondsRemaining = 0
                prepSubsecondAccum = 0
            }
            syncLiveActivity()
            if let nextPose = current {
                if wasFullyHeld {
                    audioEngine.playSFX(.holdComplete)
                    VoiceCoach.shared.speak(cue: .holdComplete, fallbackText: L("camera.hold_complete"), force: true)
                    scheduleNextPoseCue(nextPose)
                } else {
                    pendingPoseCueTask?.cancel()
                    speakPoseCue(nextPose)
                }
            }
        } else {
            prepSecondsRemaining = 0
            prepSubsecondAccum = 0
            finish()
        }
    }

    func creditCurrentPose(fullyHeld: Bool) {
        guard let pose = current else { return }
        let hold = Double(max(1, pose.holdSeconds))
        if fullyHeld {
            creditedSeconds += hold
            completedPoseCount += 1
        } else {
            creditedSeconds += min(1, max(0, progress)) * hold
        }
    }

    func finish() {
        stopTimer()
        LiveActivityManager.shared.end(token: liveActivityToken)
        liveActivityToken = nil
        guard !logged else { return }
        logged = true
        audioEngine.playSFX(.sessionComplete)
        VoiceCoach.shared.speak(cue: .sessionComplete, fallbackText: L("Session complete"), force: true)
        HapticsManager.shared.playSuccess()
        let honestSeconds = max(practiceElapsedSeconds, creditedSeconds)
        awardedMinutes = Int((honestSeconds / 60.0).rounded())
        previousStageForCompletion = SanctuaryStage.stage(forXP: app.totalXP)
        let xpBefore = app.totalXP
        if awardedMinutes >= 1 { app.completeSession(minutes: awardedMinutes, poseKey: plan.poses.first?.key) }
        earnedXPForCompletion = max(0, app.totalXP - xpBefore)
        onFinished?(awardedMinutes, completedPoseCount)
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.75)) {
            finished = true
        }
    }

    var totalPlanDurationSeconds: Int {
        max(1, plan.poses.reduce(0) { $0 + max(1, $1.holdSeconds) })
    }

    var remainingPlanSeconds: Int {
        guard let pose = current, !finished else { return 0 }
        let hold = Double(max(1, pose.holdSeconds))
        let currentRemaining = max(0, hold * (1.0 - min(1.0, max(0.0, progress))))
        let subsequent = plan.poses.dropFirst(index + 1).reduce(0) { $0 + max(1, $1.holdSeconds) }
        return prepSecondsRemaining + Int(ceil(currentRemaining)) + subsequent
    }

    var overallPlanProgress: Double {
        guard let pose = current else { return finished ? 1.0 : 0.0 }
        let completed = plan.poses.prefix(index).reduce(0.0) { $0 + Double(max(1, $1.holdSeconds)) }
        let currentHeld = Double(max(1, pose.holdSeconds)) * min(1.0, max(0.0, progress))
        return (completed + currentHeld) / Double(totalPlanDurationSeconds)
    }

    func liveActivityStepTitle(for pose: YogaPose) -> String {
        prepSecondsRemaining > 0 ? L("Get ready: %@", pose.name) : pose.name
    }

    func startLiveActivity() {
        guard let pose = current, !finished else { return }
        liveActivityToken = LiveActivityManager.shared.start(
            PracticeActivityStartConfig(
                kind: .yoga,
                title: plan.title,
                totalDurationSeconds: totalPlanDurationSeconds,
                stepTitle: liveActivityStepTitle(for: pose),
                stepIndex: index + 1,
                totalSteps: plan.poses.count,
                remainingSeconds: remainingPlanSeconds,
                initialProgress: overallPlanProgress,
                isPaused: !isPlaying || prepSecondsRemaining > 0
            )
        )
    }

    func syncLiveActivity() {
        guard let pose = current, !finished else { return }
        LiveActivityManager.shared.update(
            PracticeActivityStateUpdate(
                stepTitle: liveActivityStepTitle(for: pose),
                stepIndex: index + 1,
                totalSteps: plan.poses.count,
                remainingSeconds: remainingPlanSeconds,
                progress: overallPlanProgress,
                isPaused: !isPlaying || prepSecondsRemaining > 0
            ),
            token: liveActivityToken
        )
    }
}
