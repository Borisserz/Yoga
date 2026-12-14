internal import SwiftUI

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
    @State private var showAICamera = false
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
        }
        .onChange(of: showAICamera) { _, presenting in
            if presenting {
                isPlaying = false
                pendingPoseCueTask?.cancel()
                VoiceCoach.shared.stopSpeech()
            }
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .fullScreenCover(isPresented: $showAICamera) {
            if let pose = current { AICameraSessionView(poseKey: pose.key) }
        }
        .confirmationDialog("Leave Session?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                stopTimer()
                VoiceCoach.shared.stopSpeech()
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
                gradient: current?.gradient ?? plan.gradient,
                onTogglePlay: { isPlaying.toggle(); HapticsManager.shared.playLightImpact() },
                onOpenCamera: { showAICamera = true; HapticsManager.shared.playLightImpact() },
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

    // MARK: - Timer / flow

    private func startTimer() {
        stopTimer()
        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, isPlaying, !finished, let pose = current else { continue }
                practiceElapsedSeconds += 0.1
                withAnimation(.linear(duration: 0.1)) { progress += 0.1 / Double(max(1, pose.holdSeconds)) }
                if progress >= 1 { advance(poseFullyHeld: true) }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = nil
    }

    private func speakPoseCue(_ pose: YogaPose) {
        VoiceCoach.shared.speak(
            cue: .pose(pose.key),
            fallbackText: pose.instructions.first ?? pose.name,
            force: true
        )
    }

    private func scheduleNextPoseCue(_ pose: YogaPose) {
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1850))
            guard !Task.isCancelled, !finished, isPlaying, !showAICamera else { return }
            speakPoseCue(pose)
        }
    }

    private func requestAdvance() {
        let isLast = index >= plan.poses.count - 1
        if isLast && !hasMeaningfulPractice {
            showEmptyPracticeAlert = true
            HapticsManager.shared.playLightImpact()
            return
        }
        advance(poseFullyHeld: false)
    }

    private func advance(poseFullyHeld: Bool = false) {
        guard !finished, !logged else { return }
        let wasFullyHeld = poseFullyHeld || progress >= 0.98
        HapticsManager.shared.playLightImpact()
        creditCurrentPose(fullyHeld: wasFullyHeld)
        if index < plan.poses.count - 1 {
            index += 1
            progress = 0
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

    private func creditCurrentPose(fullyHeld: Bool) {
        guard let pose = current else { return }
        let hold = Double(max(1, pose.holdSeconds))
        if fullyHeld {
            creditedSeconds += hold
            completedPoseCount += 1
        } else {
            creditedSeconds += min(1, max(0, progress)) * hold
        }
    }

    private func finish() {
        stopTimer()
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
}

private struct GuidedPoseHeaderBar: View {
    let poseNumber: Int
    let totalPoses: Int
    let onClose: () -> Void
    let onOpenMixer: () -> Void

    var body: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Text(L("Pose %lld of %lld", poseNumber, totalPoses))
                .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            Spacer()
            Button(action: onOpenMixer) {
                Image(systemName: "slider.horizontal.3").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85)).frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .accessibilityLabel("Sound & Audio Mixer")
        }
    }
}

private struct GuidedPoseInstructionCard: View {
    let text: String

    var body: some View {
        Text(text).font(.system(size: 14, weight: .medium)).multilineTextAlignment(.center)
            .foregroundStyle(.white.opacity(0.85)).lineSpacing(3).padding(18).frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.white.opacity(0.06), lineWidth: 1.0))
    }
}

private struct GuidedPoseDialView: View {
    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.04), lineWidth: 12).frame(width: 230, height: 230)
            Circle()
                .fill(LinearGradient(colors: pose.gradient, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.08))
                .frame(width: 220, height: 220).scaleEffect(pulseOrb ? 1.05 : 0.96).blur(radius: 5)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(LinearGradient(colors: pose.gradient, startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .frame(width: 230, height: 230).rotationEffect(.degrees(-90))
                .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 8)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 233, height: 233).rotationEffect(.degrees(-90)).blur(radius: 0.5)
            VStack(spacing: 10) {
                AnimatedPoseView(pose: pose, size: 76).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.5))
                    .shadow(color: pose.gradient.first?.opacity(0.35) ?? .clear, radius: 8).padding(.bottom, 2)
                Text(pose.name).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).padding(.horizontal, 20)
                Text(L("%lld / %lld sec", Int(progress * Double(pose.holdSeconds)), pose.holdSeconds))
                    .font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(width: 250, height: 250)
    }
}

private struct GuidedSessionControlsView: View {
    let isPlaying: Bool
    let isLastPose: Bool
    let gradient: [Color]
    let onTogglePlay: () -> Void
    let onOpenCamera: () -> Void
    let onAdvance: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                Button(action: onTogglePlay) {
                    Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1.0))
                }
                .buttonStyle(.tactile)

                Button(action: onOpenCamera) {
                    Label("AI Camera", systemImage: "camera.viewfinder")
                        .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.indigo)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Color.indigo.opacity(0.15), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.indigo.opacity(0.35), lineWidth: 1.0))
                }
                .buttonStyle(.tactile)
            }

            Button(action: onAdvance) {
                Text(isLastPose ? "Finish Session" : "Next Pose")
                    .font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                    .shadow(color: gradient.first?.opacity(0.4) ?? .clear, radius: 10, y: 4)
            }
            .buttonStyle(.tactile)
        }
    }
}
