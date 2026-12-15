internal import SwiftUI

struct BreathCoachView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selected: BreathPattern = YogaLibrary.breathPatterns.first
        ?? BreathPattern(titleKey: "breath.box", inhale: 4, hold: 4, exhale: 4, rounds: 6, color: .cyan)
    @State private var phase = L("phase.ready")
    @State private var phaseRemaining: Double?
    @State private var scale: CGFloat = 0.65
    @State private var running = false
    @State private var breathingTask: Task<Void, Never>?
    @State private var animateBackground = false
    @State private var ambientPlaying = false
    @State private var showAudioMixer = false
    @State private var liveActivityToken: UUID?

    private var isAudibleSound: Bool { ambientPlaying && !audioEngine.settings.isMuted }

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    headerSection(palette: palette)
                    patternSelectorRow(palette: palette)
                    BreathSphereView(
                        selected: selected,
                        phase: phase,
                        phaseRemaining: phaseRemaining,
                        scale: scale,
                        palette: palette
                    )
                    BreathSummaryCard(selected: selected, palette: palette)
                    actionRow(palette: palette)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Breathing")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    HapticsManager.shared.playLightImpact()
                    showAudioMixer = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                }
                .accessibilityLabel("Sound & Audio Mixer")
            }
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .onAppear {
            animateBackground = true
            ambientPlaying = audioEngine.isAmbiencePlaying && !audioEngine.settings.isMuted
        }
        .onChange(of: audioEngine.isAmbiencePlaying) { _, isPlaying in
            ambientPlaying = isPlaying && !audioEngine.settings.isMuted
        }
        .onChange(of: audioEngine.settings.isMuted) { _, isMuted in
            ambientPlaying = !isMuted && audioEngine.isAmbiencePlaying
        }
        .onDisappear {
            reset()
            audioEngine.stopAmbience()
            ambientPlaying = false
        }
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 6) {
            Text(L("breath.coach.title")).font(SanctuaryFont.serifDisplay(26)).foregroundStyle(palette.textPrimary)
            Text(L("breath.coach.subtitle")).font(SanctuaryFont.roundedBody(14)).foregroundStyle(palette.textSecondary).multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    private func patternSelectorRow(palette: SanctuaryPalette) -> some View {
        let chipAnim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(YogaLibrary.breathPatterns) { pattern in
                BreathPatternCard(pattern: pattern, isActive: selected == pattern, palette: palette) {
                    withAnimation(chipAnim) { selected = pattern }
                    HapticsManager.shared.playLightImpact()
                }
                .disabled(running)
            }
        }
    }

    private func actionRow(palette: SanctuaryPalette) -> some View {
        let activeText: Color = palette.isDark ? .black : .white
        return HStack(spacing: 14) {
            Button {
                running ? reset() : runPattern()
            } label: {
                Label(
                    running ? L("breath.coach.reset") : L("breath.coach.start"),
                    systemImage: running ? "arrow.counterclockwise" : "play.fill"
                )
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(running ? palette.textPrimary : activeText)
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .background(running ? AnyShapeStyle(palette.elevatedSurface) : AnyShapeStyle(palette.primaryAccent), in: Capsule())
                .overlay(Capsule().strokeBorder(running ? palette.border : Color.clear, lineWidth: 1))
                .shadow(color: running ? .clear : palette.primaryAccent.opacity(0.28), radius: 10, y: 4)
            }
            .buttonStyle(.tactile)

            Button {
                if isAudibleSound {
                    audioEngine.pauseAmbience()
                    ambientPlaying = false
                } else {
                    if audioEngine.settings.isMuted {
                        audioEngine.settings.isMuted = false
                    }
                    ambientPlaying = audioEngine.playAmbience()
                    HapticsManager.shared.playLightImpact()
                }
            } label: {
                ZStack {
                    Circle().fill(palette.elevatedSurface).frame(width: 52, height: 52)
                    Image(systemName: isAudibleSound ? "speaker.wave.3.fill" : "speaker.slash.fill")
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(palette.textPrimary)
                }
                .sanctuaryGlass(cornerRadius: 26)
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(isAudibleSound ? L("ambient.a11y.mute") : L("ambient.a11y.play"))
        }
        .padding(.bottom, 16)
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
                    targetScale: shouldReduceMotion ? 0.85 : 1.0,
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
                phaseRemaining = nil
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
        let clock = ContinuousClock()
        let start = clock.now
        phase = config.label
        phaseRemaining = config.duration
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
        while !Task.isCancelled {
            let elapsed = start.duration(to: clock.now)
            let elapsedSeconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            let remaining = config.duration - elapsedSeconds
            if remaining <= 0.02 { break }
            let sessionElapsed = context.phaseStartOffset + elapsedSeconds
            let sessionRemaining = max(0, Int(ceil(context.totalSessionSeconds - sessionElapsed)))
            phaseRemaining = max(0.0, remaining)
            LiveActivityManager.shared.update(
                PracticeActivityStateUpdate(
                    stepTitle: config.label,
                    stepIndex: context.round,
                    totalSteps: context.totalRounds,
                    remainingSeconds: sessionRemaining,
                    progress: sessionElapsed / context.totalSessionSeconds,
                    isPaused: false
                ),
                token: token
            )
            try? await Task.sleep(for: .seconds(min(0.1, remaining)))
        }
    }

    func reset() {
        breathingTask?.cancel()
        breathingTask = nil
        VoiceCoach.shared.stopSpeech()
        LiveActivityManager.shared.end(token: liveActivityToken)
        liveActivityToken = nil
        running = false
        phaseRemaining = nil
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.5)) {
            phase = L("phase.ready")
            scale = 0.65
        }
    }
}

private struct BreathPatternCard: View {
    let pattern: BreathPattern
    let isActive: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        let breathAsset = pattern.titleKey.replacingOccurrences(of: ".", with: "_")
        let cadence = [
            BreathPattern.formattedSeconds(pattern.inhale),
            BreathPattern.formattedSeconds(pattern.hold),
            BreathPattern.formattedSeconds(pattern.exhale)
        ].joined(separator: "-")
        Button(action: action) {
            VStack(spacing: 8) {
                if UIImage(named: breathAsset) != nil {
                    SanctuaryArtworkPortal(assetName: breathAsset, size: 44, shape: .rounded(12))
                } else {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [pattern.color.opacity(isActive ? 0.36 : 0.18), palette.elevatedSurface],
                                    center: .center,
                                    startRadius: 2,
                                    endRadius: 24
                                )
                            )
                            .frame(width: 42, height: 42).overlay(Circle().strokeBorder(pattern.color.opacity(0.4), lineWidth: 1))
                        Image(systemName: "wind").font(.system(size: 16, weight: .bold)).foregroundStyle(pattern.color)
                    }
                }
                Text(pattern.title).font(SanctuaryFont.roundedTitle(13)).foregroundStyle(palette.textPrimary).lineLimit(1).minimumScaleFactor(0.65)
                Text(cadence)
                    .font(SanctuaryFont.roundedCaption(10).monospacedDigit()).foregroundStyle(isActive ? pattern.color : palette.textSecondary)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 14).padding(.horizontal, 6)
            .sanctuaryGlass(cornerRadius: 20, tint: isActive ? pattern.color.opacity(palette.isDark ? 0.24 : 0.16) : nil)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(isActive ? pattern.color : Color.clear, lineWidth: 1.6))
            .shadow(color: isActive ? pattern.color.opacity(0.24) : .clear, radius: 10, y: 4)
        }
        .buttonStyle(.tactile)
    }
}

private struct BreathSphereView: View {
    let selected: BreathPattern
    let phase: String
    let phaseRemaining: Double?
    let scale: CGFloat
    let palette: SanctuaryPalette

    var body: some View {
        let selectedAsset = selected.titleKey.replacingOccurrences(of: ".", with: "_")
        ZStack {
            Circle().fill(selected.color.opacity(palette.isDark ? 0.14 : 0.12)).frame(width: 248 * scale, height: 248 * scale).blur(radius: 10)
            Circle()
                .stroke(
                    LinearGradient(colors: [selected.color, selected.color.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 2
                )
                .frame(width: 210 * scale, height: 210 * scale)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [selected.color.opacity(palette.isDark ? 0.34 : 0.24), palette.elevatedSurface.opacity(0.65)],
                        center: .center,
                        startRadius: 4,
                        endRadius: 100
                    )
                )
                .frame(width: 196 * scale, height: 196 * scale)
                .overlay {
                    if UIImage(named: selectedAsset) != nil {
                        Image(decorative: selectedAsset)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 112 * scale, height: 112 * scale)
                            .clipShape(Circle())
                            .opacity(0.26)
                    }
                }
                .overlay {
                    VStack(spacing: 4) {
                        Text(phase).font(SanctuaryFont.serifTitle(22)).foregroundStyle(palette.textPrimary)
                        if let remaining = phaseRemaining {
                            Text(String(format: "%.1fs", max(0.1, remaining)))
                                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                                .foregroundStyle(selected.color)
                        }
                    }
                }
                .shadow(color: selected.color.opacity(0.28), radius: 18)
        }
        .frame(height: 276)
    }
}

private struct BreathSummaryCard: View {
    let selected: BreathPattern
    let palette: SanctuaryPalette

    var body: some View {
        let summary = "\(BreathPattern.formattedSeconds(selected.inhale))s / " +
            "\(BreathPattern.formattedSeconds(selected.hold))s / " +
            "\(BreathPattern.formattedSeconds(selected.exhale))s"
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("INHALE / HOLD / EXHALE").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                Text(summary)
                    .font(SanctuaryFont.roundedTitle(15).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("TOTAL CYCLES").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                Text("\(selected.rounds) Rounds").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(selected.color)
            }
        }
        .padding(18).sanctuaryGlass(cornerRadius: 22)
    }
}
