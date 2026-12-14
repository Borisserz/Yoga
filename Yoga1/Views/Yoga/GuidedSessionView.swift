internal import SwiftUI

private enum GuidedCameraLaunch: Identifiable, Equatable {
    case singlePose(YogaPose)
    case flow(poses: [YogaPose], title: String)

    var id: String {
        switch self {
        case .singlePose(let pose): return "pose-\(pose.key)"
        case .flow(let poses, _): return "flow-\(poses.count)-\(poses.first?.key ?? "")"
        }
    }
}

/// Runs an adaptive `DailyPlan` as a guided, auto-advancing flow with a hold
/// timer per pose, optional AI camera per pose, and a completion summary that
/// logs only the time actually practiced (skipped holds are not full credit).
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
            Color.black.ignoresSafeArea()
            let currentColors = current?.gradient ?? plan.gradient
            VStack {
                Circle()
                    .fill(LinearGradient(colors: currentColors, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.15))
                    .frame(width: 320, height: 320)
                    .blur(radius: 70)
                    .offset(y: -80)
                Spacer()
            }
            .ignoresSafeArea()

            if finished {
                GuidedSessionCompletionCard(
                    plan: plan,
                    completedPoseCount: completedPoseCount,
                    awardedMinutes: awardedMinutes,
                    streakDays: app.streakDays,
                    onDone: { dismiss() }
                )
                .transition(.scale.combined(with: .opacity))
            } else if let pose = current {
                practiceContent(for: pose)
            }
        }
        .onAppear {
            startTimer()
            startLiveActivity()
            audioEngine.playSFX(.bowlStart)
            if let pose = current {
                speakPoseCue(pose)
            }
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
        .onChange(of: isPlaying) { _, _ in
            syncLiveActivity()
        }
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
        VStack(spacing: 24) {
            headerBar
            progressTrack(for: pose)
            Spacer()
            GuidedPoseDialView(pose: pose, progress: progress, pulseOrb: pulseOrb)
            if let first = pose.instructions.first {
                GuidedPoseInstructionCard(text: first)
            }
            Spacer()
            GuidedSessionControlsView(
                isPlaying: isPlaying,
                isLastPose: index == plan.poses.count - 1,
                hasMultiplePoses: plan.poses.count > 1,
                gradient: current?.gradient ?? plan.gradient,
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
                onAdvance: { requestAdvance() }
            )
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    private var headerBar: some View {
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
    }

    private func progressTrack(for pose: YogaPose) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.06))
                Capsule()
                    .fill(LinearGradient(colors: pose.gradient, startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * CGFloat(index + 1) / CGFloat(max(1, plan.poses.count)))
                    .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 4)
            }
        }
        .frame(height: 6)
        .padding(.top, 4)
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
                practiceElapsedSeconds += 0.1
                withAnimation(.linear(duration: 0.1)) { progress += 0.1 / Double(max(1, pose.holdSeconds)) }
                if progress >= 1 {
                    advance(poseFullyHeld: true)
                } else {
                    syncLiveActivity()
                }
            }
        }
    }

    func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = nil
    }

    func speakPoseCue(_ pose: YogaPose) {
        VoiceCoach.shared.speak(
            cue: .pose(pose.key),
            fallbackText: pose.instructions.first ?? pose.name,
            force: true
        )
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
            index += 1
            progress = 0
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
        if awardedMinutes >= 1 {
            app.completeSession(minutes: awardedMinutes, poseKey: plan.poses.first?.key)
        }
        onFinished?(awardedMinutes, completedPoseCount)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { finished = true }
    }

    var totalPlanDurationSeconds: Int {
        max(1, plan.poses.reduce(0) { $0 + max(1, $1.holdSeconds) })
    }

    var remainingPlanSeconds: Int {
        guard let pose = current, !finished else { return 0 }
        let hold = Double(max(1, pose.holdSeconds))
        let currentRemaining = max(0, hold * (1.0 - min(1.0, max(0.0, progress))))
        let subsequent = plan.poses.dropFirst(index + 1).reduce(0) { $0 + max(1, $1.holdSeconds) }
        return Int(ceil(currentRemaining)) + subsequent
    }

    var overallPlanProgress: Double {
        guard let pose = current else { return finished ? 1.0 : 0.0 }
        let completed = plan.poses.prefix(index).reduce(0.0) { $0 + Double(max(1, $1.holdSeconds)) }
        let currentHeld = Double(max(1, pose.holdSeconds)) * min(1.0, max(0.0, progress))
        return (completed + currentHeld) / Double(totalPlanDurationSeconds)
    }

    func startLiveActivity() {
        guard let pose = current, !finished else { return }
        liveActivityToken = LiveActivityManager.shared.start(
            PracticeActivityStartConfig(
                kind: .yoga,
                title: plan.title,
                totalDurationSeconds: totalPlanDurationSeconds,
                stepTitle: pose.name,
                stepIndex: index + 1,
                totalSteps: plan.poses.count,
                remainingSeconds: remainingPlanSeconds,
                initialProgress: overallPlanProgress,
                isPaused: !isPlaying
            )
        )
    }

    func syncLiveActivity() {
        guard let pose = current, !finished else { return }
        LiveActivityManager.shared.update(
            PracticeActivityStateUpdate(
                stepTitle: pose.name,
                stepIndex: index + 1,
                totalSteps: plan.poses.count,
                remainingSeconds: remainingPlanSeconds,
                progress: overallPlanProgress,
                isPaused: !isPlaying
            ),
            token: liveActivityToken
        )
    }
}
