internal import SwiftUI

/// Runs an adaptive `DailyPlan` as a guided, auto-advancing flow with a hold
/// timer per pose, a 5-second pose prep transition between poses, optional AI
/// camera per pose, and a completion summary that logs only practiced time.
struct GuidedSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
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
    @State private var isDiscarding = false
    @State private var wasPlayingBeforeLeavePrompt = true
    @State private var showEmptyPracticeAlert = false
    @State private var liveActivityToken: UUID?
    @State private var keepAwakeToken: UUID?
    @State private var backgroundTimestamp: Date?
    @State private var prepSecondsRemaining: Int = 0
    @State private var prepSubsecondAccum: Double = 0
    @State private var earnedXPForCompletion: Int = 0
    @State private var previousStageForCompletion: SanctuaryStage = .seedling
    @State private var hasStartedSession = false
    @State private var completedPoseKeys: [String] = []
    @State private var isBreathingCooldown = false
    @State private var breathPhaseIndex = 0
    @State private var breathRound = 1
    @State private var breathPhaseElapsed: Double = 0
    @State private var breathScale: CGFloat = 0.65
    @State private var breathPhaseLabel: String = L("phase.inhale")
    @State private var breathPhaseRemaining: Double?
    @State private var breathCueTriggeredForStep = false
    private let breathCooldownRounds = 3

    init(plan: DailyPlan, onFinished: ((Int, Int) -> Void)? = nil) {
        self.plan = plan
        self.onFinished = onFinished
    }

    private var current: YogaPose? {
        plan.poses.indices.contains(index) ? plan.poses[index] : nil
    }

    private var sessionInProgress: Bool {
        !finished && (isBreathingCooldown || index > 0 || progress > 0.02 || practiceElapsedSeconds > 0)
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
                    onDone: {
                        dismiss()
                        AppReviewManager.shared.requestReviewIfPending()
                    }
                )
                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            } else if isBreathingCooldown, let breath = plan.breath {
                GuidedBreathCooldownPhaseView(
                    pattern: breath,
                    phaseLabel: breathPhaseLabel,
                    phaseRemaining: breathPhaseRemaining,
                    scale: breathScale,
                    currentRound: breathRound,
                    totalRounds: breathCooldownRounds,
                    isPlaying: isPlaying,
                    onClose: {
                        HapticsManager.shared.playLightImpact()
                        if sessionInProgress {
                            requestLeaveConfirm()
                        } else {
                            dismiss()
                        }
                    },
                    onOpenMixer: {
                        HapticsManager.shared.playLightImpact()
                        showAudioMixer = true
                    },
                    onTogglePlay: {
                        isPlaying.toggle()
                        HapticsManager.shared.playLightImpact()
                    },
                    onFinish: {
                        finish()
                    }
                )
            } else if let pose = current {
                practiceContent(for: pose)
            } else {
                GuidedSessionEmptyStateView { dismiss() }
            }
        }
        .onAppear {
            guard let pose = current else { return }
            startTimer()
            if liveActivityToken == nil {
                startLiveActivity()
            }
            PracticeKeepAwakeManager.shared.setActive(isPlaying && !finished && cameraLaunch == nil, token: &keepAwakeToken)
            if !hasStartedSession {
                hasStartedSession = true
                audioEngine.playSFX(.bowlStart)
                speakPoseCue(pose)
            }
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) { pulseOrb = true }
            }
        }
        .onDisappear {
            stopTimer()
            PracticeKeepAwakeManager.shared.end(keepAwakeToken)
            keepAwakeToken = nil
            VoiceCoach.shared.stopSpeech()
            if cameraLaunch == nil {
                LiveActivityManager.shared.end(token: liveActivityToken)
                liveActivityToken = nil
            }
        }
        .onChange(of: isPlaying) { _, playing in
            if !playing {
                pendingPoseCueTask?.cancel()
                VoiceCoach.shared.stopSpeech()
            }
            PracticeKeepAwakeManager.shared.setActive(playing && !finished && cameraLaunch == nil, token: &keepAwakeToken)
            syncLiveActivity()
        }
        .onChange(of: finished) { _, isFinished in
            PracticeKeepAwakeManager.shared.setActive(isPlaying && !isFinished && cameraLaunch == nil, token: &keepAwakeToken)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                if isPlaying && !finished && cameraLaunch == nil {
                    backgroundTimestamp = Date()
                }
                PracticeKeepAwakeManager.shared.end(keepAwakeToken)
                keepAwakeToken = nil
            } else if newPhase == .active {
                if let bg = backgroundTimestamp {
                    backgroundTimestamp = nil
                    let delta = Date().timeIntervalSince(bg)
                    if delta > 0.3, isPlaying, !finished, cameraLaunch == nil {
                        reconcileElapsed(delta)
                    }
                }
                PracticeKeepAwakeManager.shared.setActive(isPlaying && !finished && cameraLaunch == nil, token: &keepAwakeToken)
                syncLiveActivity()
            }
        }
        .onChange(of: cameraLaunch) { oldLaunch, launch in
            PracticeKeepAwakeManager.shared.setActive(isPlaying && !finished && launch == nil, token: &keepAwakeToken)
            if launch != nil {
                isPlaying = false
                pendingPoseCueTask?.cancel()
                VoiceCoach.shared.stopSpeech()
                syncLiveActivity()
            } else if oldLaunch != nil, !finished {
                if liveActivityToken == nil {
                    startLiveActivity()
                } else {
                    syncLiveActivity()
                }
            }
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .fullScreenCover(item: $cameraLaunch) { launch in
            switch launch {
            case .singlePose(let pose):
                AICameraSessionView(
                    poseKey: pose.key,
                    isEmbeddedInGuidedSession: true,
                    onEmbeddedComplete: { completedCount, elapsedSec in
                        handleEmbeddedCameraCompletion(completedPoses: completedCount, elapsedSeconds: elapsedSec)
                    }
                )
            case .flow(let poses, let title):
                AICameraSessionView(
                    flowPoses: poses,
                    flowTitle: title,
                    isEmbeddedInGuidedSession: true,
                    onEmbeddedComplete: { completedCount, elapsedSec in
                        handleEmbeddedCameraCompletion(completedPoses: completedCount, elapsedSeconds: elapsedSec)
                    }
                )
            }
        }
        .confirmationDialog("Leave Session?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                isDiscarding = true
                stopTimer()
                VoiceCoach.shared.stopSpeech()
                LiveActivityManager.shared.end(token: liveActivityToken)
                liveActivityToken = nil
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
        .alert("Empty Practice", isPresented: $showEmptyPracticeAlert) {
            Button("Continue", role: .cancel) {}
        } message: {
            Text("Hold at least one pose before finishing. Skipping early won't count as a full session.")
        }
        .preferredColorScheme(.dark)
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
                    if sessionInProgress {
                        requestLeaveConfirm()
                    } else {
                        dismiss()
                    }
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
                isLastPose: index == plan.poses.count - 1 && plan.breath == nil,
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
    private func requestLeaveConfirm() {
        wasPlayingBeforeLeavePrompt = isPlaying
        isPlaying = false
        pendingPoseCueTask?.cancel()
        VoiceCoach.shared.stopSpeech()
        showLeaveConfirm = true
    }

    func startTimer() {
        stopTimer()
        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, isPlaying, !finished else { continue }
                if isBreathingCooldown, let breath = plan.breath {
                    tickBreathingCooldown(breath)
                    continue
                }
                guard let pose = current else { continue }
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

    private struct BreathingPhaseStep {
        let label: String
        let duration: Double
        let sfx: YogaSFX
        let cue: YogaVoiceCue
        let targetScale: CGFloat?
    }

    private func breathPhases(for pattern: BreathPattern) -> [BreathingPhaseStep] {
        var phases: [BreathingPhaseStep] = [
            BreathingPhaseStep(
                label: L("phase.inhale"),
                duration: max(0.5, pattern.inhale),
                sfx: .breathInhale,
                cue: .breathInhale,
                targetScale: reduceMotion ? 0.85 : 1.08
            )
        ]
        if pattern.hold > 0 {
            phases.append(
                BreathingPhaseStep(
                    label: L("phase.hold"),
                    duration: pattern.hold,
                    sfx: .breathHold,
                    cue: .breathHold,
                    targetScale: nil
                )
            )
        }
        phases.append(
            BreathingPhaseStep(
                label: L("phase.exhale"),
                duration: max(0.5, pattern.exhale),
                sfx: .breathExhale,
                cue: .breathExhale,
                targetScale: 0.65
            )
        )
        return phases
    }

    private func enterBreathingCooldown(breath: BreathPattern) {
        isBreathingCooldown = true
        breathRound = 1
        breathPhaseIndex = 0
        breathPhaseElapsed = 0
        breathCueTriggeredForStep = false
        breathScale = 0.65
        let phases = breathPhases(for: breath)
        if let first = phases.first {
            breathPhaseLabel = first.label
            breathPhaseRemaining = first.duration
        }
        syncLiveActivity()
    }

    private func tickBreathingCooldown(_ breath: BreathPattern) {
        let phases = breathPhases(for: breath)
        guard phases.indices.contains(breathPhaseIndex) else {
            finish()
            return
        }
        let step = phases[breathPhaseIndex]
        if !breathCueTriggeredForStep {
            breathCueTriggeredForStep = true
            breathPhaseLabel = step.label
            audioEngine.playSFX(step.sfx)
            VoiceCoach.shared.speak(cue: step.cue, fallbackText: step.label)
            switch step.sfx {
            case .breathInhale:
                HapticsManager.shared.playBreathInhale(duration: step.duration)
            case .breathHold:
                HapticsManager.shared.playBreathHold()
            case .breathExhale:
                HapticsManager.shared.playBreathExhale(duration: step.duration)
            default:
                break
            }
            if let targetScale = step.targetScale {
                if reduceMotion {
                    breathScale = targetScale
                } else {
                    withAnimation(.easeInOut(duration: step.duration)) {
                        breathScale = targetScale
                    }
                }
            }
        }

        practiceElapsedSeconds += 0.1
        creditedSeconds += 0.1
        breathPhaseElapsed += 0.1
        breathPhaseRemaining = max(0, step.duration - breathPhaseElapsed)

        if breathPhaseElapsed >= step.duration {
            breathPhaseElapsed = 0
            breathCueTriggeredForStep = false
            if breathPhaseIndex + 1 < phases.count {
                breathPhaseIndex += 1
            } else if breathRound < breathCooldownRounds {
                breathRound += 1
                breathPhaseIndex = 0
            } else {
                finish()
                return
            }
        }
        syncLiveActivity()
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
        let isFinalFlowStep = index >= plan.poses.count - 1 && plan.breath == nil
        if isFinalFlowStep && !hasMeaningfulPractice {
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
            if let breath = plan.breath, !isBreathingCooldown {
                enterBreathingCooldown(breath: breath)
            } else {
                finish()
            }
        }
    }

    func creditCurrentPose(fullyHeld: Bool) {
        guard let pose = current else { return }
        let hold = Double(max(1, pose.holdSeconds))
        if fullyHeld || progress >= 0.5 {
            if !completedPoseKeys.contains(pose.key) {
                completedPoseKeys.append(pose.key)
            }
        }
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
        if completedPoseCount > 0 || honestSeconds >= 30 {
            awardedMinutes = max(1, Int((honestSeconds / 60.0).rounded()))
        } else {
            awardedMinutes = 0
        }
        previousStageForCompletion = SanctuaryStage.stage(forXP: app.totalXP)
        let xpBefore = app.totalXP
        let recordedKeys = completedPoseKeys.isEmpty ? (plan.poses.first.map { [$0.key] } ?? []) : completedPoseKeys
        if awardedMinutes >= 1 {
            app.completeSession(
                minutes: awardedMinutes,
                poseKey: recordedKeys.first,
                poseKeys: recordedKeys
            )
        }
        earnedXPForCompletion = max(0, app.totalXP - xpBefore)
        onFinished?(awardedMinutes, completedPoseCount)
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.75)) {
            finished = true
        }
    }

    var totalPlanDurationSeconds: Int {
        let poseTotal = plan.poses.reduce(0) { $0 + max(1, $1.holdSeconds) }
        let breathTotal: Int
        if let breath = plan.breath {
            let round = max(1, Int((breath.inhale + breath.hold + breath.exhale).rounded()))
            breathTotal = round * breathCooldownRounds
        } else {
            breathTotal = 0
        }
        return max(1, poseTotal + breathTotal)
    }

    var remainingPlanSeconds: Int {
        guard !finished else { return 0 }
        if isBreathingCooldown, let breath = plan.breath {
            let roundSeconds = breath.inhale + breath.hold + breath.exhale
            let completedRounds = Double(max(0, breathRound - 1)) * roundSeconds
            let phases = breathPhases(for: breath)
            let elapsedInRound = phases.prefix(breathPhaseIndex).reduce(0.0) { $0 + $1.duration } + breathPhaseElapsed
            let totalCooldown = Double(breathCooldownRounds) * roundSeconds
            return max(0, Int(ceil(totalCooldown - completedRounds - elapsedInRound)))
        }
        guard let pose = current else { return 0 }
        let hold = Double(max(1, pose.holdSeconds))
        let currentRemaining = max(0, hold * (1.0 - min(1.0, max(0.0, progress))))
        let subsequent = plan.poses.dropFirst(index + 1).reduce(0) { $0 + max(1, $1.holdSeconds) }
        let breathRemaining: Int
        if let breath = plan.breath {
            breathRemaining = max(1, Int((breath.inhale + breath.hold + breath.exhale).rounded())) * breathCooldownRounds
        } else {
            breathRemaining = 0
        }
        return prepSecondsRemaining + Int(ceil(currentRemaining)) + subsequent + breathRemaining
    }

    var overallPlanProgress: Double {
        let total = Double(totalPlanDurationSeconds)
        let poseElapsed: Double
        if isBreathingCooldown, let breath = plan.breath {
            poseElapsed = Double(plan.poses.reduce(0) { $0 + max(1, $1.holdSeconds) })
            let roundSeconds = breath.inhale + breath.hold + breath.exhale
            let phases = breathPhases(for: breath)
            let elapsedInRound = phases.prefix(breathPhaseIndex).reduce(0.0) { $0 + $1.duration } + breathPhaseElapsed
            let breathDone = Double(max(0, breathRound - 1)) * roundSeconds + elapsedInRound
            return min(1.0, (poseElapsed + breathDone) / total)
        }
        guard let pose = current else { return finished ? 1.0 : 0.0 }
        let completed = plan.poses.prefix(index).reduce(0.0) { $0 + Double(max(1, $1.holdSeconds)) }
        let currentHeld = Double(max(1, pose.holdSeconds)) * min(1.0, max(0.0, progress))
        return (completed + currentHeld) / total
    }

    func handleEmbeddedCameraCompletion(completedPoses: Int, elapsedSeconds: TimeInterval) {
        guard completedPoses > 0 || elapsedSeconds >= 10 else { return }
        practiceElapsedSeconds += max(1, elapsedSeconds)
        if completedPoses > 0 {
            var remaining = completedPoses
            while remaining > 0 && !finished {
                creditCurrentPose(fullyHeld: true)
                remaining -= 1
                if index < plan.poses.count - 1 {
                    index += 1
                    progress = 0
                } else {
                    prepSecondsRemaining = 0
                    prepSubsecondAccum = 0
                    if let breath = plan.breath, !isBreathingCooldown {
                        enterBreathingCooldown(breath: breath)
                    } else {
                        finish()
                    }
                    return
                }
            }
            if !finished {
                prepSecondsRemaining = GuidedPrepLogic.shouldEnterPrep(nextIndex: index, totalPoses: plan.poses.count)
                    ? GuidedPrepLogic.defaultPrepSeconds
                    : 0
                prepSubsecondAccum = 0
                syncLiveActivity()
                if let currentPose = current {
                    speakPoseCue(currentPose)
                }
            }
        } else {
            creditedSeconds += elapsedSeconds
        }
    }

    func reconcileElapsed(_ delta: TimeInterval) {
        var remainingGap = delta
        while remainingGap > 0.05 && !finished {
            if isBreathingCooldown, let breath = plan.breath {
                let phases = breathPhases(for: breath)
                guard phases.indices.contains(breathPhaseIndex) else {
                    finish()
                    return
                }
                let step = phases[breathPhaseIndex]
                let stepRem = max(0.05, step.duration - breathPhaseElapsed)
                let slice = min(remainingGap, stepRem)
                practiceElapsedSeconds += slice
                creditedSeconds += slice
                breathPhaseElapsed += slice
                remainingGap -= slice
                breathPhaseRemaining = max(0, step.duration - breathPhaseElapsed)
                if breathPhaseElapsed >= step.duration {
                    breathPhaseElapsed = 0
                    breathCueTriggeredForStep = false
                    if breathPhaseIndex + 1 < phases.count {
                        breathPhaseIndex += 1
                    } else if breathRound < breathCooldownRounds {
                        breathRound += 1
                        breathPhaseIndex = 0
                    } else {
                        finish()
                        return
                    }
                }
            } else if prepSecondsRemaining > 0 {
                let sliceInt = min(prepSecondsRemaining, Int(remainingGap.rounded(.down)))
                if sliceInt > 0 {
                    prepSecondsRemaining -= sliceInt
                    remainingGap -= Double(sliceInt)
                } else {
                    prepSubsecondAccum += remainingGap
                    remainingGap = 0
                    if prepSubsecondAccum >= 1.0 {
                        prepSecondsRemaining = max(0, prepSecondsRemaining - 1)
                        prepSubsecondAccum = 0
                    }
                }
            } else if let pose = current {
                let hold = Double(max(1, pose.holdSeconds))
                let poseRem = max(0, hold * (1.0 - progress))
                let slice = min(remainingGap, poseRem)
                practiceElapsedSeconds += slice
                progress += slice / hold
                remainingGap -= slice
                if progress >= 1 {
                    advance(poseFullyHeld: true)
                }
            } else {
                break
            }
        }
    }

    func liveActivityStepTitle(for pose: YogaPose) -> String {
        if isBreathingCooldown, let breath = plan.breath {
            return "\(breath.title) · \(breathPhaseLabel)"
        }
        return prepSecondsRemaining > 0 ? L("Get ready: %@", pose.name) : pose.name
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
