internal import SwiftUI

/// Full-screen meditation player. Guided meditations walk through timed prompts;
/// open-timer meditations run a calm countdown with interval bells. Both show a
/// slowly breathing orb and log the session on completion.
struct MeditationPlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    let meditation: Meditation
    let minutes: Int

    @State private var elapsed: Double = 0
    @State private var isRunning = true
    @State private var pulse = false
    @State private var soundOn = false
    @State private var userMutedAmbience = false
    @State private var finished = false
    @State private var logged = false
    @State private var lastSegmentIndex = -1
    @State private var lastBellMinute = 0
    @State private var timerTask: Task<Void, Never>?
    @State private var showLeaveConfirm = false
    @State private var isDiscarding = false
    @State private var wasRunningBeforeLeavePrompt = true
    @State private var showAudioMixer = false
    @State private var liveActivityToken: UUID?
    @State private var keepAwakeToken: UUID?
    @State private var backgroundTimestamp: Date?

    init(meditation: Meditation, minutes: Int) {
        self.meditation = meditation
        self.minutes = minutes
    }

    private var total: Double { meditation.guided ? meditation.scriptSeconds : Double(minutes * 60) }
    private var remaining: Double { max(0, total - elapsed) }
    private var isAudibleSound: Bool { soundOn && !audioEngine.settings.isMuted }

    private func segmentIndex(at time: Double) -> Int {
        var acc = 0.0
        for (idx, seg) in meditation.segments.enumerated() {
            acc += seg.seconds
            if time < acc { return idx }
        }
        return max(0, meditation.segments.count - 1)
    }

    private var currentText: String {
        if meditation.guided, !meditation.segments.isEmpty {
            return meditation.segments[segmentIndex(at: elapsed)].text
        }
        return L("med.timer.prompt")
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: isRunning)

            LinearGradient(
                colors: meditation.gradient.map { $0.opacity(palette.isDark ? 0.28 : 0.16) },
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if finished {
                MeditationCompletionCard(
                    totalMinutes: max(1, Int((total / 60).rounded())),
                    streakDays: app.streakDays,
                    palette: palette
                ) {
                    dismiss()
                    AppReviewManager.shared.requestReviewIfPending()
                }
                    .transition(.scale.combined(with: .opacity))
            } else {
                playerContent(palette: palette)
            }
        }
        .onAppear {
            if !reduceMotion { pulse = true }
            PracticeKeepAwakeManager.shared.setActive(isRunning && !finished, token: &keepAwakeToken)
            if !audioEngine.settings.isMuted {
                soundOn = audioEngine.playAmbience()
            }
            audioEngine.playSFX(.bowlStart)
            if meditation.guided {
                VoiceCoach.shared.speak(
                    cue: .meditationIntro(meditation.key),
                    fallbackText: L("med.\(meditation.key).s1")
                )
            }
            startTimer()
            liveActivityToken = LiveActivityManager.shared.start(
                PracticeActivityStartConfig(
                    kind: .meditation,
                    title: meditation.title,
                    totalDurationSeconds: max(1, Int(total.rounded())),
                    stepTitle: currentText,
                    stepIndex: currentStepIndex,
                    totalSteps: totalStepCount,
                    remainingSeconds: Int(ceil(remaining))
                )
            )
        }
        .onChange(of: isRunning) { _, running in
            PracticeKeepAwakeManager.shared.setActive(running && !finished, token: &keepAwakeToken)
            if !running {
                VoiceCoach.shared.stopSpeech()
                if audioEngine.isAmbiencePlaying {
                    audioEngine.pauseAmbience()
                }
            } else if !finished, !userMutedAmbience, !audioEngine.settings.isMuted, !audioEngine.isAmbiencePlaying {
                soundOn = audioEngine.playAmbience()
            }
            syncLiveActivity()
        }
        .onChange(of: finished) { _, isFinished in
            PracticeKeepAwakeManager.shared.setActive(isRunning && !isFinished, token: &keepAwakeToken)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                if isRunning, !finished {
                    backgroundTimestamp = Date()
                }
                PracticeKeepAwakeManager.shared.end(keepAwakeToken)
                keepAwakeToken = nil
            } else if newPhase == .active {
                if let bg = backgroundTimestamp {
                    backgroundTimestamp = nil
                    let delta = Date().timeIntervalSince(bg)
                    if delta > 0.3, isRunning, !finished {
                        elapsed += delta
                        if elapsed >= total {
                            finish()
                        } else {
                            syncLiveActivity()
                        }
                    }
                }
                PracticeKeepAwakeManager.shared.setActive(isRunning && !finished, token: &keepAwakeToken)
            }
        }
        .onChange(of: audioEngine.isAmbiencePlaying) { _, isPlaying in
            soundOn = isPlaying && !audioEngine.settings.isMuted
        }
        .onChange(of: audioEngine.settings.isMuted) { _, isMuted in
            soundOn = !isMuted && audioEngine.isAmbiencePlaying
        }
        .onDisappear {
            timerTask?.cancel()
            timerTask = nil
            PracticeKeepAwakeManager.shared.end(keepAwakeToken)
            keepAwakeToken = nil
            audioEngine.stopAmbience()
            VoiceCoach.shared.stopSpeech()
            LiveActivityManager.shared.end(token: liveActivityToken)
            liveActivityToken = nil
            soundOn = false
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .confirmationDialog("Leave Session?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                isDiscarding = true
                timerTask?.cancel()
                timerTask = nil
                audioEngine.stopAmbience()
                VoiceCoach.shared.stopSpeech()
                LiveActivityManager.shared.end(token: liveActivityToken)
                liveActivityToken = nil
                dismiss()
            }
            Button("Keep Training", role: .cancel) {
                isRunning = wasRunningBeforeLeavePrompt
            }
        } message: {
            Text("Are you sure you want to discard this session?")
        }
        .onChange(of: showLeaveConfirm) { _, isShowing in
            guard !isDiscarding else { return }
            if !isShowing && !finished && !isRunning && wasRunningBeforeLeavePrompt {
                isRunning = true
            }
        }
    }
}

private extension MeditationPlayerView {
    func playerContent(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 24) {
            topBar(palette: palette)
            Spacer()
            MeditationBreathingOrbView(
                meditation: meditation,
                progress: CGFloat(min(1, elapsed / max(1, total))),
                timeLabel: timeString(remaining),
                pulse: pulse,
                palette: palette
            )
            Text(currentText)
                .font(SanctuaryFont.serifSubtitle(18))
                .multilineTextAlignment(.center)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 28)
                .frame(minHeight: 90)
                .id(currentText)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: currentText)
            Spacer()
            Button {
                isRunning.toggle()
                HapticsManager.shared.playLightImpact()
            } label: {
                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                    .font(.title)
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .frame(width: 72, height: 72)
                    .background(palette.primaryAccent, in: Circle())
                    .shadow(color: palette.primaryAccent.opacity(0.32), radius: 12, y: 5)
            }
            .buttonStyle(.tactile)
            .padding(.bottom, 30)
        }
        .padding()
    }

    func topBar(palette: SanctuaryPalette) -> some View {
        HStack {
            Button {
                HapticsManager.shared.playLightImpact()
                if !finished && elapsed > 1 {
                    wasRunningBeforeLeavePrompt = isRunning
                    isRunning = false
                    VoiceCoach.shared.stopSpeech()
                    showLeaveConfirm = true
                } else {
                    dismiss()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(L("Close"))
            Spacer()
            Text(meditation.title)
                .font(SanctuaryFont.serifTitle(18))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.78)
                .multilineTextAlignment(.center)
            Spacer()
            HStack(spacing: 8) {
                Button {
                    HapticsManager.shared.playLightImpact()
                    showAudioMixer = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel("Sound & Audio Mixer")

                Button {
                    if isAudibleSound {
                        userMutedAmbience = true
                        audioEngine.pauseAmbience()
                        soundOn = false
                    } else {
                        userMutedAmbience = false
                        if audioEngine.settings.isMuted {
                            audioEngine.settings.isMuted = false
                        }
                        soundOn = audioEngine.playAmbience()
                        HapticsManager.shared.playLightImpact()
                    }
                } label: {
                    Image(systemName: isAudibleSound ? "speaker.wave.3.fill" : "speaker.slash.fill")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(palette.textPrimary)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.variableColor.iterative, isActive: isAudibleSound && !reduceMotion)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(isAudibleSound ? L("ambient.a11y.mute") : L("ambient.a11y.play"))
            }
        }
    }

    func startTimer() {
        timerTask?.cancel()
        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { break }
                guard isRunning, !finished else { continue }
                elapsed += 0.1
                if elapsed >= total { finish(); break }
                syncLiveActivity()

                if meditation.guided {
                    let idx = segmentIndex(at: elapsed)
                    if idx != lastSegmentIndex {
                        let isTransition = lastSegmentIndex >= 0
                        lastSegmentIndex = idx
                        if isTransition {
                            HapticsManager.shared.playLightImpact()
                            audioEngine.playSFX(.woodChime)
                        }
                    }
                } else {
                    let minute = Int(elapsed) / 60
                    if minute > lastBellMinute {
                        lastBellMinute = minute
                        HapticsManager.shared.playLightImpact()
                        audioEngine.playSFX(.woodChime)
                    }
                }
            }
        }
    }

    func finish() {
        timerTask?.cancel()
        timerTask = nil
        LiveActivityManager.shared.end(token: liveActivityToken)
        liveActivityToken = nil
        guard !logged else { return }
        logged = true
        audioEngine.playSFX(.bowlEnd)
        HapticsManager.shared.playSuccess()
        let mins = max(1, Int((total / 60).rounded()))
        app.completeSession(minutes: mins, poseKey: "meditation.\(meditation.key)")
        if !app.earnedAchievements.contains("achievement.zen") {
            app.unlockAchievement("achievement.zen")
        }
        withAnimation(reduceMotion ? nil : .spring) { finished = true }
    }

    func timeString(_ seconds: Double) -> String {
        let totalSeconds = Int(seconds.rounded())
        return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
    }

    var currentStepIndex: Int {
        meditation.guided && !meditation.segments.isEmpty ? segmentIndex(at: elapsed) + 1 : 1
    }

    var totalStepCount: Int {
        meditation.guided && !meditation.segments.isEmpty ? meditation.segments.count : 1
    }

    func syncLiveActivity() {
        guard !finished else { return }
        LiveActivityManager.shared.update(
            PracticeActivityStateUpdate(
                stepTitle: currentText,
                stepIndex: currentStepIndex,
                totalSteps: totalStepCount,
                remainingSeconds: Int(ceil(remaining)),
                progress: elapsed / max(1, total),
                isPaused: !isRunning
            ),
            token: liveActivityToken
        )
    }
}

private struct MeditationBreathingOrbView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let meditation: Meditation
    let progress: CGFloat
    let timeLabel: String
    let pulse: Bool
    let palette: SanctuaryPalette

    var body: some View {
        let assetName = "med_cat_\(meditation.category.rawValue)"
        let orbAnimation: Animation? = reduceMotion ? nil : .easeInOut(duration: 4.5).repeatForever(autoreverses: true)

        ZStack {
            Circle()
                .fill(RadialGradient(colors: meditation.gradient.map { $0.opacity(0.45) } + [.clear], center: .center, startRadius: 10, endRadius: 135))
                .frame(width: 260, height: 260).blur(radius: 18)
                .opacity(pulse ? 0.65 : 0.30).scaleEffect(pulse && !reduceMotion ? 1.12 : 0.92)
                .animation(orbAnimation, value: pulse)

            Circle()
                .fill(LinearGradient(colors: meditation.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 226, height: 226)
                .overlay {
                    if BundledAssetRegistry.hasImage(named: assetName) {
                        Image(decorative: assetName).resizable().scaledToFill().frame(width: 226, height: 226).clipShape(Circle()).opacity(0.32)
                    } else {
                        Image(systemName: meditation.category.icon).font(.system(size: 92)).foregroundStyle(.white.opacity(0.14))
                    }
                }
                .scaleEffect(pulse && !reduceMotion ? 1.0 : 0.86)
                .shadow(color: (meditation.gradient.first ?? palette.primaryAccent).opacity(0.38), radius: 22)
                .animation(orbAnimation, value: pulse)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(LinearGradient(colors: [.white, palette.primaryAccent.opacity(0.85)], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90)).frame(width: 256, height: 256)

            Text(timeLabel)
                .font(SanctuaryFont.roundedMetric(38))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 4)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion ? nil : .linear(duration: 0.1), value: timeLabel)
        }
    }
}

private struct MeditationCompletionCard: View {
    let totalMinutes: Int
    let streakDays: Int
    let palette: SanctuaryPalette
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().fill(palette.primaryAccent.opacity(0.16)).frame(width: 84, height: 84)
                Image(systemName: "sparkles").font(.system(size: 40, weight: .semibold)).foregroundStyle(palette.primaryAccent)
            }
            Text("Take a moment").font(SanctuaryFont.serifTitle(26)).foregroundStyle(palette.textPrimary)
            Text(L("You meditated for %lld min", totalMinutes)).font(SanctuaryFont.roundedTitle(16)).foregroundStyle(palette.textSecondary)
            if streakDays > 0 {
                Text(L("%lld-day streak 🔥", streakDays)).font(SanctuaryFont.roundedCaption(14)).foregroundStyle(palette.secondaryAccent)
            }
            Button("Done", action: onDone)
                .font(SanctuaryFont.roundedTitle(16)).padding(.horizontal, 44).padding(.vertical, 14)
                .background(palette.primaryAccent, in: Capsule())
                .foregroundStyle(palette.isDark ? .black : .white).padding(.top, 8)
        }
        .padding(32).sanctuaryGlass(cornerRadius: 28).padding(.horizontal, 24)
    }
}
