internal import SwiftUI

struct BreathCoachView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var selected: BreathPattern = YogaLibrary.breathPatterns.first
        ?? BreathPattern(titleKey: "breath.box", inhale: 4, hold: 4, exhale: 4, rounds: 6, color: .cyan)
    @State private var phase = L("phase.ready")
    @State private var phaseEndDate: Date?
    @State private var scale: CGFloat = 0.65
    @State private var running = false
    @State private var breathingTask: Task<Void, Never>?
    @State private var ambientPlaying = false
    @State private var startedAmbientHere = false
    @State private var showAudioMixer = false
    @State private var liveActivityToken: UUID?
    @State private var keepAwakeToken: UUID?

    private var isAudibleSound: Bool { ambientPlaying && !audioEngine.settings.isMuted }

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ScrollView {
            VStack(spacing: 18) {
                BreathSphereView(
                    selected: selected,
                    phase: phase,
                    phaseEndDate: phaseEndDate,
                    scale: scale,
                    palette: palette
                )

                patternSelectorCarousel(palette: palette)
                    .opacity(running ? 0.55 : 1.0)
                    .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: running)

                BreathSummaryCard(selected: selected, palette: palette)

                actionRow(palette: palette)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Breathing")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    HapticsManager.shared.playLightImpact()
                    showAudioMixer = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .tint(palette.primaryAccent)
                .accessibilityLabel("Sound & Audio Mixer")
            }
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .onAppear {
            ambientPlaying = audioEngine.isAmbiencePlaying && !audioEngine.settings.isMuted
        }
        .onChange(of: audioEngine.isAmbiencePlaying) { _, isPlaying in
            ambientPlaying = isPlaying && !audioEngine.settings.isMuted
        }
        .onChange(of: audioEngine.settings.isMuted) { _, isMuted in
            ambientPlaying = !isMuted && audioEngine.isAmbiencePlaying
        }
        .onChange(of: running) { _, isRunning in
            PracticeKeepAwakeManager.shared.setActive(isRunning, token: &keepAwakeToken)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                if running {
                    reset()
                }
                PracticeKeepAwakeManager.shared.end(keepAwakeToken)
                keepAwakeToken = nil
            }
        }
        .onDisappear {
            reset()
            PracticeKeepAwakeManager.shared.end(keepAwakeToken)
            keepAwakeToken = nil
            if startedAmbientHere {
                audioEngine.stopAmbience()
                startedAmbientHere = false
            }
            ambientPlaying = false
        }
    }

    private func patternSelectorCarousel(palette: SanctuaryPalette) -> some View {
        let chipAnim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)
        return VStack(alignment: .leading, spacing: 10) {
            Text("3D Breath Rituals")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 2)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(YogaLibrary.breathPatterns) { pattern in
                        BreathPatternCard(pattern: pattern, isActive: selected == pattern, palette: palette) {
                            withAnimation(chipAnim) { selected = pattern }
                            HapticsManager.shared.playSelection()
                        }
                        .disabled(running)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func actionRow(palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            Button {
                running ? reset() : runPattern()
            } label: {
                Label(
                    running ? L("breath.coach.reset") : L("breath.coach.start"),
                    systemImage: running ? "arrow.counterclockwise" : "play.fill"
                )
                .contentTransition(.symbolEffect(.replace))
                .font(.headline)
                .foregroundStyle(running ? palette.textPrimary : palette.onPrimaryAccent)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(running ? palette.surface : palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)

            Button {
                if isAudibleSound {
                    audioEngine.pauseAmbience()
                    ambientPlaying = false
                    startedAmbientHere = false
                } else {
                    if audioEngine.settings.isMuted {
                        audioEngine.settings.isMuted = false
                    }
                    let started = audioEngine.playAmbience()
                    ambientPlaying = started
                    if started {
                        startedAmbientHere = true
                    }
                    HapticsManager.shared.playLightImpact()
                }
            } label: {
                Image(systemName: isAudibleSound ? "speaker.wave.3.fill" : "speaker.slash.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isAudibleSound ? palette.primaryAccent : palette.textSecondary)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 50, height: 50)
                    .background(palette.surface, in: Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(isAudibleSound ? L("ambient.a11y.mute") : L("ambient.a11y.play"))
        }
    }
}

private struct BreathPhaseConfig {
    let label: String
    let duration: Double
    let sfx: YogaSFX
    let voiceCue: YogaVoiceCue
    let targetScale: CGFloat?
    let onStartHaptics: @MainActor () -> Void
}

private struct BreathSessionProgressContext {
    let round: Int
    let totalRounds: Int
    let phaseStartOffset: Double
    let totalSessionSeconds: Double
}

private extension BreathCoachView {
    func phaseConfigs(for pattern: BreathPattern, shouldReduceMotion: Bool) -> [(BreathPhaseConfig, Double)] {
        var phases: [(BreathPhaseConfig, Double)] = [
            (
                BreathPhaseConfig(
                    label: L("phase.inhale"),
                    duration: pattern.inhale,
                    sfx: .breathInhale,
                    voiceCue: .breathInhale,
                    targetScale: shouldReduceMotion ? 0.85 : 1.08,
                    onStartHaptics: { HapticsManager.shared.playBreathInhale(duration: pattern.inhale) }
                ),
                0
            )
        ]
        if pattern.hold > 0 {
            phases.append((
                BreathPhaseConfig(
                    label: L("phase.hold"),
                    duration: pattern.hold,
                    sfx: .breathHold,
                    voiceCue: .breathHold,
                    targetScale: nil,
                    onStartHaptics: { HapticsManager.shared.playBreathHold() }
                ),
                pattern.inhale
            ))
        }
        phases.append((
            BreathPhaseConfig(
                label: L("phase.exhale"),
                duration: pattern.exhale,
                sfx: .breathExhale,
                voiceCue: .breathExhale,
                targetScale: 0.65,
                onStartHaptics: { HapticsManager.shared.playBreathExhale(duration: pattern.exhale) }
            ),
            pattern.inhale + pattern.hold
        ))
        return phases
    }

    func runPattern() {
        breathingTask?.cancel()
        running = true
        let pattern = selected
        let shouldReduceMotion = reduceMotion
        let roundDuration = pattern.inhale + pattern.hold + pattern.exhale
        let totalSessionSeconds = max(1.0, roundDuration * Double(pattern.rounds))
        let totalSecondsInt = max(1, Int(totalSessionSeconds.rounded()))
        let token = LiveActivityManager.shared.start(
            PracticeActivityStartConfig(
                kind: .breathing,
                title: pattern.title,
                totalDurationSeconds: totalSecondsInt,
                stepTitle: L("phase.inhale"),
                stepIndex: 1,
                totalSteps: pattern.rounds,
                remainingSeconds: totalSecondsInt
            )
        )
        liveActivityToken = token
        let phases = phaseConfigs(for: pattern, shouldReduceMotion: shouldReduceMotion)
        breathingTask = Task {
            for roundIdx in 0..<pattern.rounds {
                if Task.isCancelled { break }
                let roundStart = Double(roundIdx) * roundDuration
                for (config, offsetInRound) in phases {
                    if Task.isCancelled { break }
                    let context = BreathSessionProgressContext(
                        round: roundIdx + 1,
                        totalRounds: pattern.rounds,
                        phaseStartOffset: roundStart + offsetInRound,
                        totalSessionSeconds: totalSessionSeconds
                    )
                    await runPhase(config, shouldReduceMotion: shouldReduceMotion, context: context, token: token)
                }
            }
            if !Task.isCancelled {
                phaseEndDate = nil
                phase = L("phase.done")
                audioEngine.playSFX(.sessionComplete)
                HapticsManager.shared.playSuccess()
                LiveActivityManager.shared.end(token: token)
                if liveActivityToken == token {
                    liveActivityToken = nil
                }
                app.completeSession(minutes: max(1, Int((totalSessionSeconds / 60.0).rounded(.up))), poseKey: pattern.titleKey)
                app.unlockAchievement("achievement.breath_guru")
                running = false
            }
        }
    }

    func runPhase(
        _ config: BreathPhaseConfig,
        shouldReduceMotion: Bool,
        context: BreathSessionProgressContext,
        token: UUID
    ) async {
        guard config.duration > 0 else { return }
        phase = config.label
        phaseEndDate = Date().addingTimeInterval(config.duration)
        audioEngine.playSFX(config.sfx)
        VoiceCoach.shared.speak(cue: config.voiceCue, fallbackText: config.label, force: true)
        config.onStartHaptics()
        if let targetScale = config.targetScale {
            withAnimation(shouldReduceMotion ? nil : .easeInOut(duration: config.duration)) { scale = targetScale }
        }
        let remaining = max(0, Int(ceil(context.totalSessionSeconds - context.phaseStartOffset)))
        LiveActivityManager.shared.update(
            PracticeActivityStateUpdate(
                stepTitle: config.label,
                stepIndex: context.round,
                totalSteps: context.totalRounds,
                remainingSeconds: remaining,
                progress: context.phaseStartOffset / context.totalSessionSeconds,
                isPaused: false
            ),
            token: token
        )
        try? await Task.sleep(for: .seconds(config.duration))
    }

    func reset() {
        breathingTask?.cancel()
        breathingTask = nil
        VoiceCoach.shared.stopSpeech()
        LiveActivityManager.shared.end(token: liveActivityToken)
        liveActivityToken = nil
        running = false
        phaseEndDate = nil
        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
            phase = L("phase.ready")
            scale = 0.65
        }
    }
}
