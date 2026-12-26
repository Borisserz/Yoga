internal import SwiftUI
import Vision
import AVFoundation

struct AICameraSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager

    @State private var cameraManager = CameraManager()
    @State private var engine: AICameraSessionEngine
    @State private var keepAwakeToken: UUID?
    @State private var showLeaveConfirm = false
    @State private var isDiscarding = false
    @State private var wasPausedBeforeLeavePrompt = false
    @State private var wasPausedBeforeInterruption = false
    @State private var voiceOnlyMode = false
    @State private var peakPoseScore: Int = 0
    @State private var peakPoseName: String?
    @State private var autoCapturedPoseKeys: Set<String> = []
    @State private var stretchSavedToast = false
    @State private var showPeakShareSheet = false

    init(
        poseKey: String,
        isEmbeddedInGuidedSession: Bool = false,
        onEmbeddedComplete: ((Int, TimeInterval) -> Void)? = nil
    ) {
        _engine = State(
            wrappedValue: AICameraSessionEngine(
                poseKey: poseKey,
                isEmbeddedInGuidedSession: isEmbeddedInGuidedSession,
                onEmbeddedComplete: onEmbeddedComplete
            )
        )
    }

    init(
        flowPoses: [YogaPose],
        flowTitle: String? = nil,
        isEmbeddedInGuidedSession: Bool = false,
        onEmbeddedComplete: ((Int, TimeInterval) -> Void)? = nil
    ) {
        _engine = State(
            wrappedValue: AICameraSessionEngine(
                flowPoses: flowPoses,
                flowTitle: flowTitle,
                isEmbeddedInGuidedSession: isEmbeddedInGuidedSession,
                onEmbeddedComplete: onEmbeddedComplete
            )
        )
    }

    private var hasUnsavedProgress: Bool {
        !engine.finished && (engine.elapsedPracticeSeconds > 3 || engine.currentIndex > 0)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: false)

            if cameraManager.isSimulator {
                CameraSimulatorGuideView(
                    palette: palette,
                    pose: engine.currentPose,
                    isFlowMode: engine.isFlowMode,
                    totalPoses: engine.poses.count,
                    onDismiss: { dismiss() }
                )
            } else if cameraManager.authorizationStatus == .denied || cameraManager.authorizationStatus == .restricted {
                CameraPermissionDeniedView(
                    palette: palette,
                    isRestricted: cameraManager.authorizationStatus == .restricted
                ) { dismiss() }
            } else if cameraManager.cameraSetupError {
                cameraSetupErrorView(palette: palette)
            } else if cameraManager.isAuthorized {
                liveCameraContent(palette: palette)
            } else {
                ZStack(alignment: .topLeading) {
                    ProgressView(L("camera.starting"))
                        .foregroundStyle(palette.textPrimary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(width: 44, height: 44)
                            .sanctuaryGlass(cornerRadius: 22)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.tactile)
                    .padding()
                    .zIndex(10)
                    .accessibilityLabel(Text("Close"))
                }
            }
        }
        .onAppear {
            cameraManager.checkPermission()
            startLiveSessionIfReady()
            syncKeepAwake()
        }
        .onChange(of: cameraManager.isAuthorized) { _, _ in
            startLiveSessionIfReady()
            syncKeepAwake()
        }
        .onChange(of: engine.finished) { _, isFinished in
            syncKeepAwake()
            if isFinished {
                cameraManager.stopSession()
            }
        }
        .onChange(of: engine.isPaused) { _, _ in
            syncKeepAwake()
        }
        .onChange(of: engine.liveScore) { _, newScore in
            guard engine.supportsLiveFormCheck, !engine.finished, engine.prepSecondsRemaining == 0 else { return }
            if newScore > peakPoseScore {
                peakPoseScore = newScore
                peakPoseName = engine.currentPose.name
            }
            let currentKey = engine.currentPose.key
            if newScore >= 78 && !autoCapturedPoseKeys.contains(currentKey) && engine.elapsedPracticeSeconds >= 3 {
                autoCapturedPoseKeys.insert(currentKey)
                captureFlexibilitySnapshot(accuracy: newScore, showToast: false)
            }
        }
        .onChange(of: engine.currentIndex) { _, _ in
            cameraManager.resetHandsFreeTracker()
        }
        .onChange(of: engine.prepSecondsRemaining) { _, remaining in
            if remaining > 0 {
                cameraManager.resetHandsFreeTracker()
            }
        }
        .onChange(of: cameraManager.isInterrupted) { _, interrupted in
            if interrupted {
                wasPausedBeforeInterruption = engine.isPaused
                if !engine.isPaused {
                    engine.isPaused = true
                }
                VoiceCoach.shared.stopSpeech()
                cameraManager.resetHandsFreeTracker()
            } else if !engine.finished && !showLeaveConfirm {
                engine.isPaused = wasPausedBeforeInterruption
            }
            syncKeepAwake()
        }
        .onChange(of: cameraManager.cameraSetupError) { _, hasError in
            if hasError {
                engine.stop()
                VoiceCoach.shared.stopSpeech()
                cameraManager.stopSession()
            }
            syncKeepAwake()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard !cameraManager.isSimulator, !engine.finished else { return }
            if newPhase == .active {
                if cameraManager.isAuthorized {
                    cameraManager.resumeSessionIfNeeded()
                } else {
                    cameraManager.checkPermission()
                }
                syncKeepAwake()
            } else if newPhase == .background {
                engine.isPaused = true
                VoiceCoach.shared.stopSpeech()
                cameraManager.stopSession()
                PracticeKeepAwakeManager.shared.end(keepAwakeToken)
                keepAwakeToken = nil
            }
        }
        .onDisappear {
            PracticeKeepAwakeManager.shared.end(keepAwakeToken)
            keepAwakeToken = nil
            cameraManager.onHandsFreeGesture = nil
            cameraManager.stopSession()
            engine.stop()
            VoiceCoach.shared.stopSpeech()
        }
        .confirmationDialog("Leave Session?", isPresented: $showLeaveConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) {
                isDiscarding = true
                cameraManager.stopSession()
                engine.stop()
                VoiceCoach.shared.stopSpeech()
                dismiss()
            }
            Button("Keep Training", role: .cancel) {
                engine.isPaused = wasPausedBeforeLeavePrompt
            }
        } message: {
            Text("Are you sure you want to discard this session?")
        }
        .onChange(of: showLeaveConfirm) { _, isShowing in
            guard !isDiscarding else { return }
            if !isShowing && !engine.finished && engine.isPaused && !wasPausedBeforeLeavePrompt {
                engine.isPaused = false
            }
        }
        .sheet(isPresented: $showPeakShareSheet) {
            SessionReceiptShareSheet(
                planTitle: engine.flowTitle ?? peakPoseName ?? engine.currentPose.name,
                completedPoseCount: max(1, engine.poses.count),
                awardedMinutes: max(1, engine.totalFlowMinutes),
                earnedXP: CameraFlowSummaryMath.xpEarned(
                    minutes: max(1, engine.totalFlowMinutes),
                    averageAccuracy: engine.averageFlowAccuracy ?? (peakPoseScore > 0 ? Double(peakPoseScore) / 100.0 : nil)
                ),
                streakDays: app.streakDays,
                totalXP: app.totalXP,
                peakAccuracy: peakPoseScore > 0 ? peakPoseScore : nil
            )
        }
    }

    private func cameraSetupErrorView(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.metering.unknown")
                .font(.system(size: 46))
                .foregroundStyle(palette.secondaryAccent)
            Text(L("camera.setup_error_title"))
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
            Text(L("camera.setup_error_body"))
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button(L("Close")) {
                dismiss()
            }
            .font(SanctuaryFont.roundedTitle(15))
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .background(palette.primaryAccent, in: Capsule())
            .foregroundStyle(palette.isDark ? .black : .white)
        }
        .padding(28)
        .sanctuaryGlass(cornerRadius: 28)
        .padding(.horizontal, 24)
    }

    private func liveCameraContent(palette: SanctuaryPalette) -> some View {
        ZStack {
            CameraPreview(session: cameraManager.session) { layer in
                cameraManager.attachPreviewLayer(layer)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            if !voiceOnlyMode {
                LivePoseOverlayLayer(
                    cameraManager: cameraManager,
                    engine: engine,
                    reduceMotion: reduceMotion
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            } else {
                Color.black.opacity(0.68)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 10) {
                CameraCoachTopBar(
                    palette: palette,
                    isFlowMode: engine.isFlowMode,
                    poseIndex: engine.currentIndex,
                    totalPoses: engine.poses.count,
                    supportsLiveFormCheck: engine.supportsLiveFormCheck,
                    liveScore: engine.liveScore,
                    showHandsFreeToggle: !engine.finished,
                    canSwitchCamera: cameraManager.canSwitchCamera && !engine.finished,
                    handsFreeEnabled: $cameraManager.handsFreeEnabled,
                    onSwitchCamera: { cameraManager.switchCamera() },
                    onClose: {
                        HapticsManager.shared.playLightImpact()
                        if engine.finished {
                            finishAndDismiss()
                        } else if hasUnsavedProgress {
                            wasPausedBeforeLeavePrompt = engine.isPaused
                            engine.isPaused = true
                            VoiceCoach.shared.stopSpeech()
                            showLeaveConfirm = true
                        } else {
                            cameraManager.stopSession()
                            engine.stop()
                            VoiceCoach.shared.stopSpeech()
                            dismiss()
                        }
                    }
                )

                if !engine.finished {
                    HStack(spacing: 8) {
                        Button {
                            HapticsManager.shared.playSelection()
                            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                                voiceOnlyMode.toggle()
                            }
                        } label: {
                            Label(
                                voiceOnlyMode ? "Voice-Only Focus" : "Ghost Mirror",
                                systemImage: voiceOnlyMode ? "waveform.circle.fill" : "figure.stand.line.dotted.figure.stand"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(voiceOnlyMode ? SanctuaryPalette.night.primaryAccent : .white.opacity(0.9))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .sanctuaryGlass(cornerRadius: 18, interactive: true, paletteOverride: .night)
                        }
                        .buttonStyle(.tactile)

                        if peakPoseScore >= 85 {
                            Label("Peak \(peakPoseScore)%", systemImage: "sparkles")
                                .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                                .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .sanctuaryGlass(cornerRadius: 18, paletteOverride: .night)
                                .transition(.opacity.combined(with: .scale(scale: 0.94)))
                        }

                        Spacer()

                        Button {
                            HapticsManager.shared.playLightImpact()
                            captureFlexibilitySnapshot(
                                accuracy: max(engine.liveScore, peakPoseScore, 75),
                                showToast: true
                            )
                        } label: {
                            Label(
                                stretchSavedToast ? "Saved!" : "Save Stretch",
                                systemImage: stretchSavedToast ? "checkmark.circle.fill" : "camera.aperture"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(stretchSavedToast ? SanctuaryPalette.night.primaryAccent : .white.opacity(0.92))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .sanctuaryGlass(cornerRadius: 18, interactive: true, paletteOverride: .night)
                        }
                        .buttonStyle(.tactile)
                    }
                    .padding(.horizontal, 14)
                }

                if !engine.finished && cameraManager.isInterrupted {
                    HStack(spacing: 8) {
                        Image(systemName: "pause.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.secondaryAccent)
                        Text(L("camera.interrupted_banner"))
                            .font(SanctuaryFont.roundedCaption(12))
                            .foregroundStyle(palette.textPrimary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .sanctuaryGlass(cornerRadius: 18, tint: palette.secondaryAccent.opacity(0.18))
                    .padding(.horizontal, 16)
                    .transition(.opacity)
                }

                if !engine.finished && engine.prepSecondsRemaining > 0 {
                    CameraStepBackPrepBanner(
                        palette: palette,
                        pose: engine.currentPose,
                        secondsRemaining: engine.prepSecondsRemaining,
                        onSkipPrep: { engine.skipPrep() }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                if !engine.finished && cameraManager.handsFreeEnabled && cameraManager.handHoldProgress > 0.05 {
                    CameraHandsFreeHoldBanner(palette: palette, progress: cameraManager.handHoldProgress)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                Spacer()

                if engine.finished {
                    VStack(spacing: 12) {
                        summaryView(palette: palette)

                        Button {
                            HapticsManager.shared.playLightImpact()
                            showPeakShareSheet = true
                        } label: {
                            Label("Share 9:16 Zen Card", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                        }
                        .buttonStyle(.tactile)
                    }
                    .transition(.scale.combined(with: .opacity))
                } else {
                    CameraCoachHUDCard(
                        palette: palette,
                        pose: engine.currentPose,
                        poseName: engine.currentPose.name,
                        flowTitle: engine.flowTitle,
                        feedbackText: engine.feedbackText,
                        supportsLiveFormCheck: engine.supportsLiveFormCheck,
                        isCorrect: engine.isCorrect,
                        isPaused: engine.isPaused,
                        isFlowMode: engine.isFlowMode,
                        isLastPose: engine.currentIndex >= engine.poses.count - 1,
                        holdRemainingSeconds: engine.holdRemainingSeconds,
                        holdProgress: engine.holdProgress,
                        onTogglePause: { engine.togglePause() },
                        onSkip: { engine.skipCurrentPose(app: app) }
                    )
                }
            }
            .zIndex(10)
        }
    }

    @ViewBuilder
    private func summaryView(palette: SanctuaryPalette) -> some View {
        if engine.isFlowMode {
            let avg = engine.averageFlowAccuracy
            let mins = engine.totalFlowMinutes
            AICameraFlowSummaryCard(
                palette: palette,
                flowTitle: engine.flowTitle ?? L("AI Camera Flow"),
                scores: engine.flowScores,
                averageAccuracy: avg,
                totalMinutes: mins,
                xpEarned: engine.isEmbeddedInGuidedSession
                    ? nil
                    : CameraFlowSummaryMath.xpEarned(minutes: mins, averageAccuracy: avg),
                onDone: { finishAndDismiss() }
            )
        } else {
            let score = engine.supportsLiveFormCheck ? engine.liveScore : nil
            SessionReportCard(
                palette: palette,
                poseName: engine.currentPose.name,
                score: score,
                holdSeconds: Int(engine.targetHoldSeconds),
                xpEarned: engine.isEmbeddedInGuidedSession
                    ? nil
                    : CameraFlowSummaryMath.xpEarned(
                        forSinglePoseScore: score,
                        supportsLiveCheck: engine.supportsLiveFormCheck
                    ),
                onDone: { finishAndDismiss() }
            )
        }
    }

    private func finishAndDismiss() {
        dismiss()
        if !engine.isEmbeddedInGuidedSession {
            AppReviewManager.shared.requestReviewIfPending()
        }
    }

    private func captureFlexibilitySnapshot(accuracy: Int, showToast: Bool) {
        let poseKey = engine.currentPose.key
        let angleDegrees = engine.primaryAngle.map { Int($0.degrees.rounded()) }
        cameraManager.captureCurrentFrameSnapshot { capturedImage in
            FlexibilitySnapshotStore.shared.saveSnapshot(
                poseKey: poseKey,
                accuracy: accuracy,
                primaryAngleDegrees: angleDegrees,
                image: capturedImage
            )
            if showToast {
                HapticsManager.shared.playSuccess()
                withAnimation(SanctuaryMotion.snappy) {
                    stretchSavedToast = true
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.8))
                    withAnimation(SanctuaryMotion.snappy) {
                        stretchSavedToast = false
                    }
                }
            }
        }
    }

    private func syncKeepAwake() {
        let active = !engine.finished
            && !engine.isPaused
            && cameraManager.isAuthorized
            && !cameraManager.isSimulator
            && !cameraManager.isInterrupted
            && !cameraManager.cameraSetupError
        PracticeKeepAwakeManager.shared.setActive(active, token: &keepAwakeToken)
    }

    private func startLiveSessionIfReady() {
        guard cameraManager.isAuthorized && !cameraManager.isSimulator else { return }
        bindHandsFreeGesture()
        engine.start(
            frameProvider: { [cameraManager] in
                (
                    cameraManager.joints,
                    PoseAnalysisContext(
                        aspectRatio: cameraManager.videoAspectRatio,
                        confidences: cameraManager.jointConfidences
                    )
                )
            },
            app: app,
            reduceMotion: reduceMotion
        )
    }

    private func bindHandsFreeGesture() {
        cameraManager.onHandsFreeGesture = {
            guard !engine.finished,
                  engine.prepSecondsRemaining == 0,
                  !engine.isCorrect,
                  !cameraManager.isInterrupted else {
                return
            }
            if engine.isFlowMode {
                YogaAudioEngine.shared.playSFX(.woodChime)
                engine.skipCurrentPose(app: app)
            } else {
                YogaAudioEngine.shared.playSFX(.uiToggle)
                engine.togglePause()
            }
        }
    }
}

/// Isolates 15Hz `cameraManager.joints` updates from the main camera HUD hierarchy.
private struct LivePoseOverlayLayer: View {
    let cameraManager: CameraManager
    let engine: AICameraSessionEngine
    let reduceMotion: Bool

    var body: some View {
        PoseOverlayView(
            joints: cameraManager.joints,
            jointStates: engine.jointStates,
            primaryAngle: engine.primaryAngle,
            isCorrect: engine.isCorrect,
            reduceMotion: reduceMotion,
            videoAspectRatio: cameraManager.videoAspectRatio
        )
    }
}

#Preview {
    AICameraSessionView(flowPoses: Array(YogaLibrary.poses.prefix(3)), flowTitle: "Morning Flow")
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
