import Foundation
import Vision
internal import SwiftUI

@MainActor
@Observable
final class AICameraSessionEngine {
    let poses: [YogaPose]
    let isFlowMode: Bool
    let flowTitle: String?

    private(set) var currentIndex = 0
    private(set) var feedbackText = L("camera.initializing")
    private(set) var isCorrect = false
    var isPaused = false
    private(set) var correctTime: TimeInterval = 0
    private(set) var elapsedPracticeSeconds: TimeInterval = 0
    private(set) var totalFrames = 0
    private(set) var accuracySum: Double = 0
    private(set) var jointStates: [VNHumanBodyPoseObservation.JointName: JointAccuracy] = [:]
    private(set) var primaryAngle: AngleArcDiagnostic?
    private(set) var flowScores: [CameraFlowPoseScore] = []
    private(set) var finished = false
    private var recorded = false

    private var timer: Timer?
    private var pendingPoseCueTask: Task<Void, Never>?
    private var liveActivityToken: UUID?

    init(poseKey: String) {
        let resolved = YogaLibrary.poses.first { $0.key == poseKey }
            ?? YogaPose(key: poseKey, sanskrit: "", level: 1, holdSeconds: 10, gradient: [.mint, .teal])
        self.poses = [resolved]
        self.isFlowMode = false
        self.flowTitle = nil
    }

    init(flowPoses: [YogaPose], flowTitle: String? = nil) {
        let fallback = YogaLibrary.poses.first ?? YogaPose(
            key: "tadasana", sanskrit: "Tadasana", level: 1, holdSeconds: 30, gradient: [.mint, .teal]
        )
        self.poses = flowPoses.isEmpty ? [fallback] : flowPoses
        self.isFlowMode = true
        self.flowTitle = flowTitle
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    var currentPose: YogaPose {
        poses.indices.contains(currentIndex) ? poses[currentIndex] : poses[0]
    }

    var currentAlgorithm: YogaPoseAlgorithm {
        YogaPoseAnalyzer.getAlgorithm(for: currentPose.key)
    }

    var supportsLiveFormCheck: Bool { currentAlgorithm.supportsLiveFormCheck }

    var targetHoldSeconds: Double {
        isFlowMode ? Double(max(10, currentPose.holdSeconds)) : 10.0
    }

    var liveScore: Int {
        guard supportsLiveFormCheck, totalFrames > 0 else { return 0 }
        return Int(((accuracySum / Double(totalFrames)) * 100).rounded())
    }

    var currentPoseAccuracy: Double? {
        guard supportsLiveFormCheck, totalFrames > 0 else { return nil }
        return min(1.0, max(0.0, accuracySum / Double(totalFrames)))
    }

    var holdRemainingSeconds: Int {
        Int(ceil(max(0, targetHoldSeconds - correctTime)))
    }

    var holdProgress: Double {
        min(1.0, correctTime / max(1.0, targetHoldSeconds))
    }

    var averageFlowAccuracy: Double? {
        CameraFlowSummaryMath.averageAccuracy(from: flowScores)
    }

    var hasCompletedAnyPose: Bool {
        flowScores.contains(where: \.completed)
    }

    var totalFlowMinutes: Int {
        guard hasCompletedAnyPose else { return 0 }
        return max(1, Int((elapsedPracticeSeconds / 60.0).rounded()))
    }

    func start(
        jointsProvider: @escaping @MainActor () -> [VNHumanBodyPoseObservation.JointName: CGPoint],
        app: AppState,
        reduceMotion: Bool
    ) {
        guard timer == nil, !finished else { return }
        liveActivityToken = LiveActivityManager.shared.start(
            PracticeActivityStartConfig(
                kind: .aiCamera,
                title: activityTitle,
                totalDurationSeconds: totalActivityDurationSeconds,
                stepTitle: currentPose.name,
                stepIndex: currentIndex + 1,
                totalSteps: poses.count,
                remainingSeconds: remainingActivitySeconds
            )
        )
        if isFlowMode { speakPoseCue(currentPose) }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.processTick(joints: jointsProvider(), app: app, reduceMotion: reduceMotion)
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = nil
        if let token = liveActivityToken {
            liveActivityToken = nil
            LiveActivityManager.shared.end(token: token)
        }
    }

    func togglePause() {
        HapticsManager.shared.playLightImpact()
        isPaused.toggle()
        if isPaused { VoiceCoach.shared.stopSpeech() }
        syncLiveActivity()
    }

    func skipCurrentPose(app: AppState) {
        guard isFlowMode, !finished else { return }
        HapticsManager.shared.playLightImpact()
        pendingPoseCueTask?.cancel()
        advanceFlow(poseCompleted: false, app: app)
    }

    private func processTick(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        app: AppState,
        reduceMotion: Bool
    ) {
        guard !finished, !isPaused else { return }
        elapsedPracticeSeconds += 0.5

        let tolerance = PoseToleranceLevel.from(levelKey: app.onboardingLevelKey)
        let result = currentAlgorithm.analyzeDetailed(joints: joints, tolerance: tolerance)
        let bodyVisible = !joints.isEmpty

        if supportsLiveFormCheck {
            handleLiveAnalysis(result: result, bodyVisible: bodyVisible, app: app, reduceMotion: reduceMotion)
        } else {
            handleGuideAnalysis(result: result, bodyVisible: bodyVisible, app: app, reduceMotion: reduceMotion)
        }
        syncLiveActivity()
    }

    private func handleLiveAnalysis(
        result: PoseAnalysisResult,
        bodyVisible: Bool,
        app: AppState,
        reduceMotion: Bool
    ) {
        if bodyVisible {
            totalFrames += 1
            accuracySum += result.accuracy
        }
        if result.feedback != feedbackText || (result.isCorrect && correctTime == 0.0) {
            VoiceCoach.shared.speak(result.feedback)
        }

        let didLockOn = !isCorrect && result.isCorrect
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            feedbackText = result.feedback
            isCorrect = result.isCorrect
            jointStates = result.jointStates
            primaryAngle = result.primaryAngle
            if isCorrect {
                correctTime += 0.5
                if didLockOn {
                    YogaAudioEngine.shared.playSFX(.lockOn)
                    HapticsManager.shared.playPoseLockOn()
                }
                if correctTime >= targetHoldSeconds { handleHoldCompleted(app: app) }
            } else {
                correctTime = max(0, correctTime - 0.25)
            }
        }
    }

    private func handleGuideAnalysis(
        result: PoseAnalysisResult,
        bodyVisible: Bool,
        app: AppState,
        reduceMotion: Bool
    ) {
        if result.feedback != feedbackText { VoiceCoach.shared.speak(result.feedback) }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            feedbackText = result.feedback
            isCorrect = false
            jointStates = [:]
            primaryAngle = nil
            if bodyVisible {
                correctTime += 0.5
                if correctTime == 0.5 { HapticsManager.shared.playLightImpact() }
                if correctTime >= targetHoldSeconds { handleHoldCompleted(app: app) }
            } else {
                correctTime = max(0, correctTime - 0.25)
            }
        }
    }

    private func handleHoldCompleted(app: AppState) {
        let isFinalFlowPose = isFlowMode && currentIndex >= poses.count - 1
        if isFinalFlowPose {
            HapticsManager.shared.playSuccess()
            advanceFlow(poseCompleted: true, app: app)
            return
        }
        YogaAudioEngine.shared.playSFX(.holdComplete)
        HapticsManager.shared.playSuccess()
        VoiceCoach.shared.speak(cue: .holdComplete, fallbackText: L("camera.hold_complete"), force: true)
        if isFlowMode {
            advanceFlow(poseCompleted: true, app: app)
        } else {
            completeSinglePoseSession(app: app)
        }
    }

    private func advanceFlow(poseCompleted: Bool, app: AppState) {
        let entry = CameraFlowPoseScore(
            poseKey: currentPose.key,
            poseName: currentPose.name,
            accuracy: currentPoseAccuracy,
            completed: poseCompleted
        )
        flowScores.append(entry)

        if currentIndex < poses.count - 1 {
            currentIndex += 1
            resetPoseMetrics()
            syncLiveActivity()
            if poseCompleted {
                schedulePoseCue(currentPose)
            } else {
                speakPoseCue(currentPose)
            }
        } else {
            completeFlowSession(app: app)
        }
    }

    private func resetPoseMetrics() {
        correctTime = 0
        totalFrames = 0
        accuracySum = 0
        isCorrect = false
        isPaused = false
        jointStates = [:]
        primaryAngle = nil
        feedbackText = L("camera.initializing")
    }

    private func speakPoseCue(_ pose: YogaPose) {
        VoiceCoach.shared.speak(cue: .pose(pose.key), fallbackText: pose.instructions.first ?? pose.name, force: true)
    }

    private func schedulePoseCue(_ pose: YogaPose) {
        pendingPoseCueTask?.cancel()
        pendingPoseCueTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1850))
            guard let self, !Task.isCancelled, !self.finished, !self.isPaused else { return }
            self.speakPoseCue(pose)
        }
    }

    private func completeSinglePoseSession(app: AppState) {
        guard !recorded else { return }
        recorded = true
        stop()
        app.completeSession(minutes: 1, poseKey: currentPose.key, accuracy: currentPoseAccuracy)
        withAnimation(.spring) { finished = true }
    }

    private func completeFlowSession(app: AppState) {
        guard !recorded else { return }
        recorded = true
        stop()
        let minutes = totalFlowMinutes
        let average = averageFlowAccuracy
        if minutes > 0 {
            app.completeSession(minutes: minutes, poseKey: poses.first?.key, accuracy: average)
            YogaAudioEngine.shared.playSFX(.sessionComplete)
            VoiceCoach.shared.speak(cue: .sessionComplete, fallbackText: L("Session complete"), force: true)
        }
        withAnimation(.spring) { finished = true }
    }
}

private extension AICameraSessionEngine {
    var activityTitle: String {
        flowTitle ?? (isFlowMode ? L("AI Camera Flow") : currentPose.name)
    }

    var totalActivityDurationSeconds: Int {
        if isFlowMode {
            return max(1, poses.reduce(0) { $0 + max(10, $1.holdSeconds) })
        }
        return max(1, Int(targetHoldSeconds.rounded()))
    }

    var remainingActivitySeconds: Int {
        let subsequent = isFlowMode
            ? poses.dropFirst(currentIndex + 1).reduce(0) { $0 + max(10, $1.holdSeconds) }
            : 0
        return holdRemainingSeconds + subsequent
    }

    var overallActivityProgress: Double {
        let completedDuration = isFlowMode
            ? poses.prefix(currentIndex).reduce(0.0) { $0 + Double(max(10, $1.holdSeconds)) }
            : 0.0
        let currentHeld = min(targetHoldSeconds, max(0, correctTime))
        return (completedDuration + currentHeld) / Double(totalActivityDurationSeconds)
    }

    func syncLiveActivity() {
        guard let token = liveActivityToken, !finished else { return }
        LiveActivityManager.shared.update(
            PracticeActivityStateUpdate(
                stepTitle: currentPose.name,
                stepIndex: currentIndex + 1,
                totalSteps: poses.count,
                remainingSeconds: remainingActivitySeconds,
                progress: overallActivityProgress,
                isPaused: isPaused
            ),
            token: token
        )
    }
}
