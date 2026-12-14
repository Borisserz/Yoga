internal import SwiftUI
import Vision
import AVFoundation

struct AICameraSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @State private var cameraManager = CameraManager()

    let poseKey: String
    private let displayName: String
    private let algorithm: YogaPoseAlgorithm

    @State private var feedbackText = L("camera.initializing")
    @State private var isCorrect = false
    @State private var correctTime: TimeInterval = 0
    @State private var timer: Timer?

    @State private var totalFrames = 0
    @State private var correctFrames = 0
    @State private var finished = false
    @State private var recorded = false

    private let targetHoldSeconds = 10.0

    private var supportsLiveFormCheck: Bool { algorithm.supportsLiveFormCheck }

    init(poseKey: String) {
        self.poseKey = poseKey
        self.displayName = YogaLibrary.displayName(forKey: poseKey)
        self.algorithm = YogaPoseAnalyzer.getAlgorithm(for: poseKey)
    }

    private var liveScore: Int {
        guard supportsLiveFormCheck else { return 0 }
        return totalFrames > 0 ? Int(Double(correctFrames) / Double(totalFrames) * 100) : 0
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if cameraManager.isSimulator {
                CameraSimulatorUnsupportedView { dismiss() }
            } else if cameraManager.authorizationStatus == .denied || cameraManager.authorizationStatus == .restricted {
                CameraPermissionDeniedView { dismiss() }
            } else if cameraManager.isAuthorized {
                liveCameraContent
            } else {
                ProgressView("Starting camera…").foregroundStyle(.white)
            }
        }
        .onAppear {
            cameraManager.checkPermission()
            startAnalysisLoop()
        }
        .onDisappear {
            cameraManager.stopSession()
            timer?.invalidate()
            timer = nil
            VoiceCoach.shared.stopSpeech()
        }
    }

    private var liveCameraContent: some View {
        ZStack {
            CameraPreview(session: cameraManager.session).ignoresSafeArea()
            PoseOverlayView(joints: cameraManager.joints).ignoresSafeArea()
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white)
                            .shadow(radius: 4)
                    }
                    Spacer()
                    if supportsLiveFormCheck {
                        ScoreBadge(score: liveScore)
                    } else {
                        GuideModeBadge()
                    }
                }
                .padding()

                Spacer()

                if finished {
                    SessionReportCard(
                        poseName: displayName,
                        score: supportsLiveFormCheck ? liveScore : nil,
                        holdSeconds: Int(targetHoldSeconds),
                        xpEarned: supportsLiveFormCheck ? (10 + Int(Double(liveScore) / 100.0 * 20)) : 10
                    ) { dismiss() }
                    .transition(.scale.combined(with: .opacity))
                } else {
                    coachCard
                }
            }
        }
    }

    private var coachCard: some View {
        VStack(spacing: 8) {
            Text(displayName).font(.headline).foregroundStyle(.white.opacity(0.8))
            if !supportsLiveFormCheck {
                Text("Guide practice").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.55))
            }
            Text(feedbackText)
                .font(.title2.bold())
                .foregroundStyle(isCorrect ? .mint : .yellow)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
            ProgressView(value: min(correctTime / targetHoldSeconds, 1.0))
                .tint(supportsLiveFormCheck ? .mint : .teal)
                .padding(.horizontal)
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding()
        .padding(.bottom, 20)
    }

    private func startAnalysisLoop() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            Task { @MainActor in processAnalysisTick() }
        }
    }

    private func processAnalysisTick() {
        guard !finished else { return }
        let result = algorithm.analyze(joints: cameraManager.joints)
        let bodyVisible = !cameraManager.joints.isEmpty
        if supportsLiveFormCheck {
            handleLiveAnalysis(result: result, bodyVisible: bodyVisible)
        } else {
            handleGuideAnalysis(result: result, bodyVisible: bodyVisible)
        }
    }

    private func handleLiveAnalysis(result: (isCorrect: Bool, feedback: String), bodyVisible: Bool) {
        if bodyVisible {
            totalFrames += 1
            if result.isCorrect { correctFrames += 1 }
        }
        if result.feedback != feedbackText || (result.isCorrect && correctTime == 0.0) {
            VoiceCoach.shared.speak(result.feedback)
        }

        // Fire lock-on audio + haptics strictly on false -> true transition.
        let didLockOn = !isCorrect && result.isCorrect
        withAnimation {
            feedbackText = result.feedback
            isCorrect = result.isCorrect
            if isCorrect {
                correctTime += 0.5
                if didLockOn {
                    YogaAudioEngine.shared.playSFX(.lockOn)
                    HapticsManager.shared.playPoseLockOn()
                }
                if correctTime >= targetHoldSeconds { completeSession() }
            } else {
                correctTime = max(0, correctTime - 0.25)
            }
        }
    }

    private func handleGuideAnalysis(result: (isCorrect: Bool, feedback: String), bodyVisible: Bool) {
        if result.feedback != feedbackText {
            VoiceCoach.shared.speak(result.feedback)
        }
        withAnimation {
            feedbackText = result.feedback
            isCorrect = false
            if bodyVisible {
                correctTime += 0.5
                if correctTime == 0.5 { HapticsManager.shared.playLightImpact() }
                if correctTime >= targetHoldSeconds { completeSession() }
            } else {
                correctTime = max(0, correctTime - 0.25)
            }
        }
    }

    private func completeSession() {
        guard !recorded else { return }
        recorded = true
        timer?.invalidate()
        timer = nil
        YogaAudioEngine.shared.playSFX(.holdComplete)
        HapticsManager.shared.playSuccess()
        VoiceCoach.shared.speak(cue: .holdComplete, fallbackText: L("camera.hold_complete"), force: true)

        let accuracy: Double? = supportsLiveFormCheck
            ? (totalFrames > 0 ? Double(correctFrames) / Double(totalFrames) : 0)
            : nil
        app.completeSession(minutes: 1, poseKey: poseKey, accuracy: accuracy)

        withAnimation(.spring) { finished = true }
    }
}

private struct CameraPermissionDeniedView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "camera.slash.fill").font(.system(size: 56)).foregroundStyle(.red)
                .padding().background(Color.red.opacity(0.12), in: Circle())
            VStack(spacing: 8) {
                Text("Camera Access Required").font(.title2.bold()).foregroundStyle(.white)
                Text(
                    "Pose practice needs camera access to show your body outline and give form tips "
                        + "when available for this pose. Please enable it in Settings."
                )
                .font(.body).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.65)).padding(.horizontal, 28)
            }
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            } label: {
                Text("Open Settings").font(.headline).foregroundStyle(.black)
                    .padding(.vertical, 14).padding(.horizontal, 28).background(Color.mint, in: Capsule())
            }.buttonStyle(.plain).padding(.top, 8)
            Button("Close", action: onDismiss).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.7)).buttonStyle(.plain)
            Spacer()
        }.padding(.horizontal, 24)
    }
}

private struct CameraSimulatorUnsupportedView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "laptopcomputer").font(.system(size: 56)).foregroundStyle(.orange)
                .padding().background(Color.orange.opacity(0.12), in: Circle())
            VStack(spacing: 8) {
                Text("Simulator Not Supported").font(.title2.bold()).foregroundStyle(.white)
                Text("The iOS Simulator does not support the camera. Run on a physical device for pose camera practice.")
                    .font(.body).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.65)).padding(.horizontal, 28)
            }
            Button("Close", action: onDismiss).font(.headline).foregroundStyle(.black)
                .padding(.vertical, 14).padding(.horizontal, 28).background(Color.mint, in: Capsule()).buttonStyle(.plain)
            Spacer()
        }.padding(.horizontal, 24)
    }
}

private struct ScoreBadge: View {
    let score: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "target")
            Text(L("score.percent", score)).font(.headline.monospacedDigit())
        }
        .foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 6).background(.ultraThinMaterial, in: Capsule())
    }
}

private struct GuideModeBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "book.fill")
            Text(L("guide.badge")).font(.headline)
        }
        .foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 6).background(.ultraThinMaterial, in: Capsule())
    }
}

private struct SessionReportCard: View {
    let poseName: String
    let score: Int?
    let holdSeconds: Int
    let xpEarned: Int
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("Session complete").font(.title2.bold())
            Text(poseName).font(.headline).foregroundStyle(.secondary)
            if let score {
                ScoreRing(score: score).frame(width: 130, height: 130)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 48)).foregroundStyle(.teal)
                    Text("Guide practice complete").font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.frame(height: 130)
            }
            HStack(spacing: 24) {
                if let score { ReportStat(title: "Accuracy", value: L("score.percent", score)) } else { ReportStat(title: "Mode", value: L("Guide mode")) }
                ReportStat(title: "Hold time", value: L("%lld s", holdSeconds))
                ReportStat(title: "XP", value: L("xp.earned", xpEarned))
            }
            Button("Done", action: onDone).buttonStyle(.borderedProminent).tint(.mint)
        }
        .padding(24).frame(maxWidth: .infinity).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding().padding(.bottom, 24)
    }
}

private struct ReportStat: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(.mint)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct ScoreRing: View {
    let score: Int

    private var tint: Color {
        switch score {
        case 80...: return .mint
        case 50..<80: return .yellow
        default: return .orange
        }
    }

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.15), lineWidth: 12)
            Circle().trim(from: 0, to: CGFloat(score) / 100.0).stroke(tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)").font(.system(size: 36, weight: .bold, design: .rounded)).foregroundStyle(tint)
        }
        .animation(.easeOut(duration: 0.6), value: score)
    }
}
