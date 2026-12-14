internal import SwiftUI

/// Immersive single-pose timer that opens from **Start Standard Practice**.
/// Large animated pose, step-synced coaching copy, and a completion beat —
/// without the camera coach.
struct StandardPosePracticeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @Environment(YogaAudioEngine.self) private var audioEngine

    let pose: YogaPose

    @State private var progress: Double = 0
    @State private var isPlaying = false
    @State private var practiceTask: Task<Void, Never>?
    @State private var pulseOrb = false
    @State private var ringBreath = false
    @State private var appear = false
    @State private var finished = false
    @State private var logged = false
    @State private var showLeaveConfirm = false
    @State private var showAudioMixer = false
    @State private var stepIndex = 0

    private var holdSeconds: Int { max(1, pose.holdSeconds) }

    private var elapsedSeconds: Int { Int(progress * Double(holdSeconds)) }

    private var currentStep: String {
        guard !pose.instructions.isEmpty else { return L("Hold the pose and breathe steadily.") }
        return pose.instructions[min(stepIndex, pose.instructions.count - 1)]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack {
                Circle()
                    .fill(LinearGradient(colors: pose.gradient, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.18))
                    .frame(width: 340, height: 340)
                    .blur(radius: 80)
                    .scaleEffect(ringBreath ? 1.08 : 0.92)
                    .offset(y: -60)
                Spacer()
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            if finished {
                StandardPoseCompletionView(pose: pose, elapsedSeconds: elapsedSeconds) {
                    HapticsManager.shared.playSuccess()
                    dismiss()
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
            audioEngine.playSFX(.bowlStart)
            VoiceCoach.shared.speak(
                cue: .pose(pose.key),
                fallbackText: pose.instructions.first ?? pose.name,
                force: true
            )
        }
        .onDisappear {
            stopTimer()
            VoiceCoach.shared.stopSpeech()
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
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
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.tactile)

            Button { finishEarly() } label: {
                Text("Finish")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(LinearGradient(colors: pose.gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                    .shadow(color: pose.gradient.first?.opacity(0.35) ?? .clear, radius: 8, y: 3)
            }
            .buttonStyle(.tactile)
        }
    }

    // MARK: - Timer

    private func startEntrance() {
        if reduceMotion {
            appear = true; pulseOrb = true; ringBreath = true
            return
        }
        withAnimation(.easeOut(duration: 0.45)) { appear = true }
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { pulseOrb = true }
        withAnimation(.easeInOut(duration: 3.6).repeatForever(autoreverses: true)) { ringBreath = true }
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

private struct StandardPoseHeaderBar: View {
    let pose: YogaPose
    let onClose: () -> Void
    let onOpenMixer: () -> Void

    var body: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white.opacity(0.5))
            }
            .accessibilityLabel(L("Close"))
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("STANDARD PRACTICE").font(.system(size: 9, weight: .black, design: .rounded))
                    .tracking(1.6).foregroundStyle(pose.gradient.first ?? .mint)
                Text(pose.sanskrit).font(.system(size: 12, weight: .medium, design: .serif).italic())
                    .foregroundStyle(.white.opacity(0.45))
            }
            Button(action: onOpenMixer) {
                Image(systemName: "slider.horizontal.3").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85)).frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .accessibilityLabel("Sound & Audio Mixer")
            .padding(.leading, 8)
        }
    }
}

private struct StandardPoseStepCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pose: YogaPose
    let stepIndex: Int
    let currentStep: String

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles").font(.system(size: 12, weight: .bold)).foregroundStyle(pose.gradient.first ?? .mint)
                    Text(L("Step %lld of %lld", stepIndex + 1, max(1, pose.instructions.count)))
                        .font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.7))
                    Spacer()
                }
                Text(currentStep).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.leading).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    .id(stepIndex)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85), value: stepIndex)

            if pose.instructions.count > 1 {
                HStack(spacing: 6) {
                    ForEach(0..<pose.instructions.count, id: \.self) { i in
                        Capsule()
                            .fill(i == stepIndex
                                  ? AnyShapeStyle(LinearGradient(colors: pose.gradient, startPoint: .leading, endPoint: .trailing))
                                  : AnyShapeStyle(Color.white.opacity(0.15)))
                            .frame(width: i == stepIndex ? 18 : 7, height: 7)
                            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: stepIndex)
                    }
                }
            }
        }
    }
}

private struct StandardPoseDialView: View {
    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool
    let elapsedSeconds: Int
    let holdSeconds: Int

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.05), lineWidth: 14).frame(width: 250, height: 250)
            Circle()
                .fill(LinearGradient(colors: pose.gradient.map { $0.opacity(0.12) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 236, height: 236).scaleEffect(pulseOrb ? 1.05 : 0.96).blur(radius: 4)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(LinearGradient(colors: pose.gradient, startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .frame(width: 250, height: 250).rotationEffect(.degrees(-90))
                .shadow(color: pose.gradient.first?.opacity(0.45) ?? .clear, radius: 10)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 254, height: 254).rotationEffect(.degrees(-90)).blur(radius: 0.5)
            VStack(spacing: 10) {
                AnimatedPoseView(pose: pose, size: 88).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1.5))
                    .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 10)
                Text(pose.name).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).padding(.horizontal, 16)
                Text(L("%lld / %lld sec", elapsedSeconds, holdSeconds))
                    .font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(width: 270, height: 270)
    }
}

private struct StandardPoseCompletionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pose: YogaPose
    let elapsedSeconds: Int
    let onDone: () -> Void

    @State private var flareRotation: Double = 0

    var body: some View {
        VStack(spacing: 28) {
            ZStack {
                Image(systemName: "sun.max.fill").font(.system(size: 120))
                    .foregroundStyle(pose.gradient.first?.opacity(0.1) ?? Color.mint.opacity(0.1))
                    .rotationEffect(.degrees(flareRotation)).blur(radius: 2)
                VStack(spacing: 14) {
                    AnimatedPoseView(pose: pose, size: 72).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.5))
                    Text("Pose Complete").font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(pose.name).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.65))
                    Text(L("%lld sec practiced", max(1, elapsedSeconds)))
                        .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(pose.gradient.first ?? .mint)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background((pose.gradient.first ?? .mint).opacity(0.12), in: Capsule())
                }
            }
            Button(action: onDone) {
                Text("Done").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(LinearGradient(colors: pose.gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
            }
            .buttonStyle(.tactile).padding(.horizontal, 28)
        }
        .padding(24)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) { flareRotation = 360 }
        }
    }
}

#Preview {
    StandardPosePracticeView(pose: YogaLibrary.poses[0])
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
