internal import SwiftUI

/// Guided relaxation space. Time is only logged when the user stays ≥ 1 minute.
struct AmbientSceneView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine

    @State private var clockStartDate = Date()
    @State private var activeForegroundSeconds: TimeInterval = 0
    @State private var activeSegmentStartedAt: Date?
    @State private var didLogSession = false
    @State private var startedAmbientHere = false
    @State private var ambienceWasPlayingBeforeEntry = false
    @State private var showAudioMixer = false
    @State private var keepAwakeToken: UUID?

    init() {}

    var body: some View {
        let activeScape = audioEngine.settings.selectedSoundscape
        let theme = SoundscapeVisualTheme.theme(for: activeScape)
        let isAnimating = !reduceMotion && scenePhase == .active

        ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
                let elapsed = isAnimating ? max(0.0, timeline.date.timeIntervalSince(clockStartDate)) : 0.0
                let smoothExpansion = breathingExpansion(elapsed: elapsed, isAnimating: isAnimating)

                ZStack {
                    locationArtworkBackdrop(scape: activeScape, theme: theme, expansion: smoothExpansion, isAnimating: isAnimating)
                    if isAnimating {
                        SoundscapeAtmosphereCanvas(theme: theme, expansion: smoothExpansion, elapsed: elapsed)
                    }
                }
            }

            VStack(spacing: 16) {
                topBar(theme: theme)
                locationHeader(scape: activeScape, theme: theme)
                Spacer(minLength: 8)
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
                    let elapsed = isAnimating ? max(0.0, timeline.date.timeIntervalSince(clockStartDate)) : 0.0
                    let smoothExpansion = breathingExpansion(elapsed: elapsed, isAnimating: isAnimating)
                    breathingGuideRing(theme: theme, expansion: smoothExpansion)
                }
                Spacer(minLength: 8)
                locationGalleryStrip(activeScape: activeScape)
                bottomControls(theme: theme)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 22)
        }
        .sheet(isPresented: $showAudioMixer) { AudioMixerSheet() }
        .onAppear {
            clockStartDate = Date()
            activeForegroundSeconds = 0
            activeSegmentStartedAt = (scenePhase == .active) ? Date() : nil
            didLogSession = false
            PracticeKeepAwakeManager.shared.setActive(scenePhase == .active, token: &keepAwakeToken)
            let alreadyPlaying = audioEngine.isAmbiencePlaying
            ambienceWasPlayingBeforeEntry = alreadyPlaying
            if !alreadyPlaying {
                startedAmbientHere = audioEngine.playAmbience()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            PracticeKeepAwakeManager.shared.setActive(newPhase == .active, token: &keepAwakeToken)
            if newPhase == .active {
                if activeSegmentStartedAt == nil {
                    activeSegmentStartedAt = Date()
                }
            } else if let started = activeSegmentStartedAt {
                activeForegroundSeconds += Date().timeIntervalSince(started)
                activeSegmentStartedAt = nil
            }
        }
        .onDisappear {
            PracticeKeepAwakeManager.shared.end(keepAwakeToken)
            keepAwakeToken = nil
            if startedAmbientHere {
                audioEngine.stopAmbience()
                startedAmbientHere = false
            }
            logIfMeaningful()
        }
        .accessibilityLabel("Ambient relaxation breathing guide")
        .preferredColorScheme(.dark)
    }

    private func breathingExpansion(elapsed: Double, isAnimating: Bool) -> Double {
        guard isAnimating else { return 0.6 }
        let cyclePos = elapsed.truncatingRemainder(dividingBy: 8.0)
        if cyclePos < 4.0 {
            return 0.5 - 0.5 * cos((cyclePos / 4.0) * .pi)
        }
        return 0.5 + 0.5 * cos(((cyclePos - 4.0) / 4.0) * .pi)
    }

    private func totalElapsedSeconds(at now: Date) -> Int {
        let segment = activeSegmentStartedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0
        return max(0, Int((activeForegroundSeconds + segment).rounded(.down)))
    }

    private func formattedTime(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func locationArtworkBackdrop(
        scape: YogaSoundscape,
        theme: SoundscapeVisualTheme,
        expansion: Double,
        isAnimating: Bool
    ) -> some View {
        GeometryReader { geo in
            ZStack {
                Image(decorative: theme.artworkName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(isAnimating ? (1.04 + expansion * 0.035) : 1.04)
                    .clipped()
                    .id(scape)
                    .transition(.opacity)

                LinearGradient(
                    colors: [
                        theme.scrimTop.opacity(0.62),
                        theme.scrimTop.opacity(0.28),
                        theme.scrimBottom.opacity(0.86)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                RadialGradient(
                    colors: [theme.accent.opacity(0.16 + expansion * 0.12), .clear],
                    center: .center,
                    startRadius: 20,
                    endRadius: max(geo.size.width, geo.size.height) * 0.55
                )
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.65), value: scape)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func topBar(theme: SoundscapeVisualTheme) -> some View {
        HStack {
            Button {
                HapticsManager.shared.playLightImpact()
                logIfMeaningfulThenDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(L("Close"))

            Spacer()

            TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                let elapsedSeconds = totalElapsedSeconds(at: timeline.date)
                let goalReached = elapsedSeconds >= 60

                HStack(spacing: 6) {
                    Image(systemName: goalReached ? "checkmark.circle.fill" : "clock.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(goalReached ? theme.accent : .white.opacity(0.82))
                    Text(formattedTime(elapsedSeconds))
                        .font(SanctuaryFont.roundedMetric(13))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .sanctuaryGlass(cornerRadius: 20, paletteOverride: .night)
            }

            Spacer()

            Button {
                HapticsManager.shared.playLightImpact()
                showAudioMixer = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel("Sound & Audio Mixer")
        }
    }

    private func locationHeader(scape: YogaSoundscape, theme: SoundscapeVisualTheme) -> some View {
        VStack(spacing: 6) {
            Text("Relaxation Space")
                .font(SanctuaryFont.roundedCaption(11))
                .tracking(1.6)
                .textCase(.uppercase)
                .foregroundStyle(theme.accent)

            Text(L(scape.titleKey))
                .font(SanctuaryFont.serifDisplay(30))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
                .multilineTextAlignment(.center)
                .id(scape)
                .transition(.opacity)

            Text(L(theme.taglineKey))
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(.white.opacity(0.84))
                .multilineTextAlignment(.center)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: scape)
    }

    private func breathingGuideRing(theme: SoundscapeVisualTheme, expansion: Double) -> some View {
        let ringScale = 0.88 + expansion * 0.22
        let ringAngle = -90.0 + expansion * 180.0

        return ZStack {
            Circle()
                .stroke(theme.secondary.opacity(0.20), lineWidth: 1.25)
                .frame(width: 246, height: 246)
                .scaleEffect(0.90 + expansion * 0.18)

            Circle()
                .stroke(
                    LinearGradient(
                        colors: [theme.accent.opacity(0.85), theme.secondary.opacity(0.32), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 2.2
                )
                .frame(width: 214, height: 214)
                .scaleEffect(ringScale)
                .rotationEffect(.degrees(ringAngle))

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.22 + expansion * 0.16),
                            theme.accent.opacity(0.24 + expansion * 0.16),
                            theme.secondary.opacity(0.08),
                            .clear
                        ],
                        center: .center,
                        startRadius: 6,
                        endRadius: 96
                    )
                )
                .frame(width: 192, height: 192)
                .scaleEffect(0.84 + expansion * 0.24)

            Circle()
                .stroke(Color.white.opacity(0.32 + expansion * 0.24), lineWidth: 1.2)
                .frame(width: 136, height: 136)
                .scaleEffect(0.82 + expansion * 0.28)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.75 + expansion * 0.20),
                            theme.accent.opacity(0.55),
                            theme.secondary.opacity(0.18),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: 34
                    )
                )
                .frame(width: 68, height: 68)
                .scaleEffect(0.72 + expansion * 0.42)
                .shadow(color: theme.accent.opacity(0.45), radius: 18 + expansion * 14)
        }
        .accessibilityHidden(true)
    }

    private func locationGalleryStrip(activeScape: YogaSoundscape) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(YogaSoundscape.allCases) { scape in
                        SoundscapeLocationCard(
                            soundscape: scape,
                            isSelected: activeScape == scape
                        ) {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.82)) {
                                audioEngine.crossfadeAmbience(to: scape)
                                proxy.scrollTo(scape.id, anchor: .center)
                            }
                            if !ambienceWasPlayingBeforeEntry {
                                startedAmbientHere = true
                            }
                            HapticsManager.shared.playLightImpact()
                        }
                        .id(scape.id)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            }
            .onChange(of: activeScape) { _, newScape in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                    proxy.scrollTo(newScape.id, anchor: .center)
                }
            }
        }
    }

    private func bottomControls(theme: SoundscapeVisualTheme) -> some View {
        let isAudible = audioEngine.isAmbiencePlaying && !audioEngine.settings.isMuted

        return HStack(spacing: 12) {
            Button {
                HapticsManager.shared.playLightImpact()
                if isAudible {
                    audioEngine.pauseAmbience()
                } else {
                    if audioEngine.settings.isMuted {
                        audioEngine.settings.isMuted = false
                    }
                    if !ambienceWasPlayingBeforeEntry {
                        startedAmbientHere = true
                    }
                    _ = audioEngine.playAmbience()
                }
            } label: {
                Image(systemName: isAudible ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 50, height: 50)
                    .sanctuaryGlass(cornerRadius: 25, interactive: true, paletteOverride: .night)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(isAudible ? "Pause Ambience" : "Play Ambience")

            Button {
                HapticsManager.shared.playLightImpact()
                logIfMeaningfulThenDismiss()
            } label: {
                Text("Leave Space")
                    .font(SanctuaryFont.roundedTitle(16))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(theme.accent, in: Capsule())
                    .shadow(color: theme.accent.opacity(0.38), radius: 12, y: 4)
                    .contentShape(Capsule())
            }
            .buttonStyle(.tactile)
        }
    }

    private func logIfMeaningfulThenDismiss() {
        logIfMeaningful()
        dismiss()
    }

    private func logIfMeaningful() {
        guard !didLogSession else { return }
        if let started = activeSegmentStartedAt {
            activeForegroundSeconds += Date().timeIntervalSince(started)
            activeSegmentStartedAt = nil
        }
        let elapsed = activeForegroundSeconds
        guard elapsed >= 60 else { return }
        didLogSession = true
        let minutes = max(1, Int((elapsed / 60.0).rounded(.down)))
        app.completeSession(minutes: minutes, poseKey: "ambient_relax")
    }
}

#Preview {
    AmbientSceneView()
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
