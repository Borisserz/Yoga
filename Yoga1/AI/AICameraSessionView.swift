internal import SwiftUI
import Vision
import AVFoundation

struct AICameraSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager

    @State private var cameraManager = CameraManager()
    @State private var engine: AICameraSessionEngine

    init(poseKey: String) {
        _engine = State(wrappedValue: AICameraSessionEngine(poseKey: poseKey))
    }

    init(flowPoses: [YogaPose], flowTitle: String? = nil) {
        _engine = State(wrappedValue: AICameraSessionEngine(flowPoses: flowPoses, flowTitle: flowTitle))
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
                CameraPermissionDeniedView(palette: palette) { dismiss() }
            } else if cameraManager.isAuthorized {
                liveCameraContent(palette: palette)
            } else {
                ProgressView(L("camera.starting"))
                    .foregroundStyle(palette.textPrimary)
            }
        }
        .onAppear {
            cameraManager.checkPermission()
            startLiveSessionIfReady()
        }
        .onChange(of: cameraManager.isAuthorized) { _, _ in
            startLiveSessionIfReady()
        }
        .onDisappear {
            cameraManager.onHandsFreeGesture = nil
            cameraManager.stopSession()
            engine.stop()
            VoiceCoach.shared.stopSpeech()
        }
    }

    private func liveCameraContent(palette: SanctuaryPalette) -> some View {
        ZStack {
            CameraPreview(session: cameraManager.session).ignoresSafeArea()
            PoseOverlayView(
                joints: cameraManager.joints,
                jointStates: engine.jointStates,
                primaryAngle: engine.primaryAngle,
                isCorrect: engine.isCorrect,
                reduceMotion: reduceMotion
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                CameraCoachTopBar(
                    palette: palette,
                    isFlowMode: engine.isFlowMode,
                    poseIndex: engine.currentIndex,
                    totalPoses: engine.poses.count,
                    supportsLiveFormCheck: engine.supportsLiveFormCheck,
                    liveScore: engine.liveScore,
                    showHandsFreeToggle: !engine.finished,
                    handsFreeEnabled: $cameraManager.handsFreeEnabled,
                    onClose: { dismiss() }
                )

                if !engine.finished && cameraManager.handsFreeEnabled && cameraManager.handHoldProgress > 0.05 {
                    CameraHandsFreeHoldBanner(palette: palette, progress: cameraManager.handHoldProgress)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                Spacer()

                if engine.finished {
                    summaryView(palette: palette)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    CameraCoachHUDCard(
                        palette: palette,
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
                xpEarned: CameraFlowSummaryMath.xpEarned(minutes: mins, averageAccuracy: avg),
                onDone: { dismiss() }
            )
        } else {
            let score = engine.supportsLiveFormCheck ? engine.liveScore : nil
            SessionReportCard(
                palette: palette,
                poseName: engine.currentPose.name,
                score: score,
                holdSeconds: Int(engine.targetHoldSeconds),
                xpEarned: CameraFlowSummaryMath.xpEarned(
                    forSinglePoseScore: score,
                    supportsLiveCheck: engine.supportsLiveFormCheck
                ),
                onDone: { dismiss() }
            )
        }
    }

    private func startLiveSessionIfReady() {
        guard cameraManager.isAuthorized && !cameraManager.isSimulator else { return }
        bindHandsFreeGesture()
        engine.start(
            jointsProvider: { cameraManager.joints },
            app: app,
            reduceMotion: reduceMotion
        )
    }

    private func bindHandsFreeGesture() {
        cameraManager.onHandsFreeGesture = {
            guard !engine.finished else { return }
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

#Preview {
    AICameraSessionView(flowPoses: Array(YogaLibrary.poses.prefix(3)), flowTitle: "Morning Flow")
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
}
