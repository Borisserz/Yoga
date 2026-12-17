import Foundation
import Vision
internal import SwiftUI

@MainActor
@Observable
final class AICameraSessionEngine {
    static let initialPrepSeconds = 5
    static let transitionPrepSeconds = 4

    let poses: [YogaPose]
    let isFlowMode: Bool
    let flowTitle: String?
    let isEmbeddedInGuidedSession: Bool
    @ObservationIgnored var onEmbeddedComplete: ((Int, TimeInterval) -> Void)?

    private(set) var currentIndex = 0
    private(set) var prepSecondsRemaining: Int = AICameraSessionEngine.initialPrepSeconds
    private var prepHalfTickToggle = false
    private var consecutiveMissTicks = 0
    private var lastCameraPromptDate: Date = .distantPast
    private var didSpeakLockOnForPose = false
    private var didSpeakPoseCueForCurrentPose = false
    private(set) var feedbackText = L("camera.prep_step_back")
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

    @ObservationIgnored nonisolated(unsafe) private var tickTask: Task<Void, Never>?
    @ObservationIgnored nonisolated(unsafe) private var pendingPoseCueTask: Task<Void, Never>?
    private var liveActivityToken: UUID?

    init(
        poseKey: String,
        isEmbeddedInGuidedSession: Bool = false,
        onEmbeddedComplete: ((Int, TimeInterval) -> Void)? = nil
    ) {
        let resolved = YogaLibrary.poses.first { $0.key == poseKey }
            ?? YogaPose(key: poseKey, sanskrit: "", level: 1, holdSeconds: 10, gradient: [.mint, .teal])
        self.poses = [resolved]
        self.isFlowMode = false
        self.flowTitle = nil
        self.isEmbeddedInGuidedSession = isEmbeddedInGuidedSession
        self.onEmbeddedComplete = onEmbeddedComplete
    }

    init(
        flowPoses: [YogaPose],
        flowTitle: String? = nil,
        isEmbeddedInGuidedSession: Bool = false,
        onEmbeddedComplete: ((Int, TimeInterval) -> Void)? = nil
    ) {
        let fallback = YogaLibrary.poses.first ?? YogaPose(
            key: "tadasana", sanskrit: "Tadasana", level: 1, holdSeconds: 30, gradient: [.mint, .teal]
        )
        self.poses = flowPoses.isEmpty ? [fallback] : flowPoses
        self.isFlowMode = true
        self.flowTitle = flowTitle
        self.isEmbeddedInGuidedSession = isEmbeddedInGuidedSession
        self.onEmbeddedComplete = onEmbeddedComplete
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {
        tickTask?.cancel()
        pendingPoseCueTask?.cancel()
    }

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
        start(
            frameProvider: { (jointsProvider(), .default) },
            app: app,
            reduceMotion: reduceMotion
        )
    }

    func start(
        frameProvider: @escaping @MainActor () -> (PoseJointMap, PoseAnalysisContext),
        app: AppState,
        reduceMotion: Bool
    ) {
        guard tickTask == nil, !finished else { return }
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
        if prepSecondsRemaining > 0 {
            VoiceCoach.shared.speak(cue: .cameraPrepStepBack, fallbackText: L("camera.prep_step_back"))
        } else {
            speakPoseCue(currentPose)
        }
        tickTask = Task { @MainActor [weak self, weak app] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self, let app else { break }
                let (joints, context) = frameProvider()
                self.processTick(joints: joints, context: context, app: app, reduceMotion: reduceMotion)
            }
        }
    }

    func stop() {
        tickTask?.cancel()
        tickTask = nil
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

    func skipPrep() {
        guard prepSecondsRemaining > 0, !finished else { return }
        HapticsManager.shared.playLightImpact()
        prepSecondsRemaining = 0
        prepHalfTickToggle = false
        consecutiveMissTicks = 0
        lastCameraPromptDate = Date()
        feedbackText = L("camera.initializing")
        if !didSpeakPoseCueForCurrentPose {
            speakPoseCue(currentPose)
        }
        syncLiveActivity()
    }

    func processTickForTesting(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        app: AppState,
        reduceMotion: Bool = true,
        context: PoseAnalysisContext = .default
    ) {
        processTick(joints: joints, context: context, app: app, reduceMotion: reduceMotion)
    }

    private func processTick(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        context: PoseAnalysisContext = .default,
        app: AppState,
        reduceMotion: Bool
    ) {
        guard !finished, !isPaused else { return }

        if prepSecondsRemaining > 0 {
            feedbackText = L("camera.prep_step_back")
            prepHalfTickToggle.toggle()
            if !prepHalfTickToggle {
                prepSecondsRemaining = max(0, prepSecondsRemaining - 1)
                if (1...3).contains(prepSecondsRemaining) {
                    HapticsManager.shared.playLightImpact()
                    if prepSecondsRemaining == 3 { YogaAudioEngine.shared.playSFX(.woodChime) }
                } else if prepSecondsRemaining == 0 {
                    HapticsManager.shared.playLightImpact()
                    lastCameraPromptDate = Date()
                    feedbackText = L("camera.initializing")
                    if !didSpeakPoseCueForCurrentPose {
                        speakPoseCue(currentPose)
                    }
                }
            }
            syncLiveActivity()
            return
        }

        elapsedPracticeSeconds += 0.5

        let tolerance = PoseToleranceLevel.from(levelKey: app.onboardingLevelKey)
        let result = currentAlgorithm.analyzeDetailed(joints: joints, tolerance: tolerance, context: context)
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
        let didLockOn = !isCorrect && result.isCorrect
        if didLockOn && !didSpeakLockOnForPose {
            didSpeakLockOnForPose = true
            VoiceCoach.shared.speak(cue: .cameraGreatForm, fallbackText: result.feedback)
        } else if !bodyVisible && Date().timeIntervalSince(lastCameraPromptDate) >= 8.0 {
            lastCameraPromptDate = Date()
            VoiceCoach.shared.speak(cue: .cameraStepInFrame, fallbackText: result.feedback)
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            feedbackText = result.feedback
            isCorrect = result.isCorrect
            jointStates = result.jointStates
            primaryAngle = result.primaryAngle
            if isCorrect {
                consecutiveMissTicks = 0
                correctTime += 0.5
                if didLockOn {
                    YogaAudioEngine.shared.playSFX(.lockOn)
                    HapticsManager.shared.playPoseLockOn()
                }
                if correctTime >= targetHoldSeconds { handleHoldCompleted(app: app) }
            } else {
                consecutiveMissTicks += 1
                if consecutiveMissTicks >= 2 {
                    correctTime = max(0, correctTime - 0.2)
                }
            }
        }
    }

    private func handleGuideAnalysis(
        result: PoseAnalysisResult,
        bodyVisible: Bool,
        app: AppState,
        reduceMotion: Bool
    ) {
        if !bodyVisible && Date().timeIntervalSince(lastCameraPromptDate) >= 8.0 {
            lastCameraPromptDate = Date()
            VoiceCoach.shared.speak(cue: .cameraStepInFrame, fallbackText: result.feedback)
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            feedbackText = result.feedback
            isCorrect = false
            jointStates = [:]
            primaryAngle = nil
            if bodyVisible {
                consecutiveMissTicks = 0
                correctTime += 0.5
                if correctTime == 0.5 { HapticsManager.shared.playLightImpact() }
                if correctTime >= targetHoldSeconds { handleHoldCompleted(app: app) }
            } else {
                consecutiveMissTicks += 1
                if consecutiveMissTicks >= 2 {
                    correctTime = max(0, correctTime - 0.2)
                }
            }
        }
    }
}

private extension AICameraSessionEngine {
    func handleHoldCompleted(app: AppState) {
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

    func advanceFlow(poseCompleted: Bool, app: AppState) {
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

    func resetPoseMetrics() {
        correctTime = 0
        consecutiveMissTicks = 0
        didSpeakLockOnForPose = false
        didSpeakPoseCueForCurrentPose = false
        lastCameraPromptDate = .distantPast
        prepSecondsRemaining = Self.transitionPrepSeconds
        prepHalfTickToggle = false
        totalFrames = 0
        accuracySum = 0
        isCorrect = false
        isPaused = false
        jointStates = [:]
        primaryAngle = nil
        feedbackText = L("camera.prep_step_back")
    }

    func speakPoseCue(_ pose: YogaPose) {
        didSpeakPoseCueForCurrentPose = true
        VoiceCoach.shared.speak(cue: .pose(pose.key), fallbackText: pose.instructions.first ?? pose.name, force: true)
    }

    func schedulePoseCue(_ pose: YogaPose) {
        pendingPoseCueTask?.cancel()
        didSpeakPoseCueForCurrentPose = true
        pendingPoseCueTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1850))
            guard let self, !Task.isCancelled, !self.finished, !self.isPaused else { return }
            self.speakPoseCue(pose)
        }
    }

    func completeSinglePoseSession(app: AppState) {
        guard !recorded else { return }
        recorded = true
        stop()
        if isEmbeddedInGuidedSession {
            onEmbeddedComplete?(1, elapsedPracticeSeconds)
        } else {
            app.completeSession(minutes: 1, poseKey: currentPose.key, accuracy: currentPoseAccuracy)
        }
        withAnimation(.spring) { finished = true }
    }

    func completeFlowSession(app: AppState) {
        guard !recorded else { return }
        recorded = true
        stop()
        let completedCount = flowScores.filter(\.completed).count
        let minutes = totalFlowMinutes
        let average = averageFlowAccuracy
        if isEmbeddedInGuidedSession {
            if completedCount > 0 || elapsedPracticeSeconds >= 10 {
                onEmbeddedComplete?(completedCount, elapsedPracticeSeconds)
            }
        } else if minutes > 0 {
            let completedKeys = flowScores.filter(\.completed).map(\.poseKey)
            let recordedKeys = completedKeys.isEmpty ? poses.map(\.key) : completedKeys
            app.completeSession(
                minutes: minutes,
                poseKey: recordedKeys.first,
                poseKeys: recordedKeys,
                accuracy: average
            )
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
