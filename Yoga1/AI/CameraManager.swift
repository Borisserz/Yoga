internal import SwiftUI
@preconcurrency import AVFoundation
import Vision
import Observation

// MARK: - CameraManager

@MainActor
@Observable
final class CameraManager {
    static let handsFreeDefaultsKey = "yoga_camera_handsfree_v1"

    var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    var isAuthorized = false
    var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    var isSimulator = false

    var handsFreeEnabled: Bool {
        didSet {
            defaults.set(handsFreeEnabled, forKey: Self.handsFreeDefaultsKey)
            handsFreeBox.value = handsFreeEnabled
            if !handsFreeEnabled {
                handsFreeTracker.reset()
                handHoldProgress = 0
            }
        }
    }
    private(set) var handHoldProgress: Double = 0
    var onHandsFreeGesture: (() -> Void)?

    let session = AVCaptureSession()
    private let defaults: UserDefaults
    private let handsFreeBox: AtomicBoolBox
    private var handsFreeTracker = HandsFreeHoldTracker()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.yoga1.sessionQueue", qos: .userInitiated)
    private let cameraQueue = DispatchQueue(label: "com.yoga1.cameraQueue", qos: .userInitiated)
    private var cameraDelegate: CameraDelegate?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedHandsFree = defaults.object(forKey: Self.handsFreeDefaultsKey) as? Bool ?? true
        self.handsFreeEnabled = savedHandsFree
        self.handsFreeBox = AtomicBoolBox(savedHandsFree)
        #if targetEnvironment(simulator)
        isSimulator = true
        #endif
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    func checkPermission() {
        #if targetEnvironment(simulator)
        isSimulator = true
        return
        #else
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        authorizationStatus = status

        switch status {
        case .authorized:
            isAuthorized = true
            setupSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.authorizationStatus = granted ? .authorized : .denied
                    self.isAuthorized = granted
                    if granted { self.setupSession() }
                }
            }
        default:
            isAuthorized = false
        }
        #endif
    }

    private func setupSession() {
        guard !session.isRunning else { return }
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720

        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
              session.canAddInput(videoInput) else {
            session.commitConfiguration()
            return
        }

        try? videoDevice.lockForConfiguration()
        if videoDevice.isFocusModeSupported(.continuousAutoFocus) {
            videoDevice.focusMode = .continuousAutoFocus
        }
        if videoDevice.isExposureModeSupported(.continuousAutoExposure) {
            videoDevice.exposureMode = .continuousAutoExposure
        }
        videoDevice.unlockForConfiguration()

        session.addInput(videoInput)

        let smoother = JointSmoother(alpha: 0.3)
        let delegate = CameraDelegate(handsFreeBox: handsFreeBox) { [weak self] result in
            Task { @MainActor [weak self] in
                self?.handleVisionResult(result, smoother: smoother)
            }
        }
        self.cameraDelegate = delegate

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(delegate, queue: cameraQueue)

        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
            if let connection = videoOutput.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(90) {
                    connection.videoRotationAngle = 90
                }
                if connection.isVideoMirroringSupported {
                    connection.isVideoMirrored = true
                }
            }
        }

        session.commitConfiguration()
        let captureSession = session
        sessionQueue.async {
            if !captureSession.isRunning {
                captureSession.startRunning()
            }
        }
    }

    func stopSession() {
        videoOutput.setSampleBufferDelegate(nil, queue: nil)
        handsFreeTracker.reset()
        handHoldProgress = 0
        let captureSession = session
        sessionQueue.async {
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    private func handleVisionResult(_ result: VisionFrameResult, smoother: JointSmoother) {
        if let rawJoints = result.joints {
            joints = smoother.smooth(rawJoints)
        }
        guard handsFreeEnabled, let isOpenPalm = result.isOpenPalmDetected else { return }
        let outcome = handsFreeTracker.update(isOpenPalmDetected: isOpenPalm, at: Date())
        handHoldProgress = outcome.progress
        if outcome.didTrigger {
            onHandsFreeGesture?()
        }
    }
}

// MARK: - JointSmoother

@MainActor
private final class JointSmoother {
    private var smoothed: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    private let alpha: CGFloat

    init(alpha: CGFloat) {
        self.alpha = alpha
    }

    nonisolated deinit {}

    func smooth(_ newJoints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        for (key, newPoint) in newJoints {
            if let existing = smoothed[key] {
                smoothed[key] = CGPoint(
                    x: existing.x + alpha * (newPoint.x - existing.x),
                    y: existing.y + alpha * (newPoint.y - existing.y)
                )
            } else {
                smoothed[key] = newPoint
            }
        }
        smoothed = smoothed.filter { newJoints.keys.contains($0.key) }
        return smoothed
    }
}

// MARK: - FrameCounter

nonisolated final class FrameCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func incrementAndCheck(stride: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        count += 1
        return count % max(1, stride) == 0
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        count = 0
    }
}

// MARK: - VisionProcessor

nonisolated final class VisionProcessor: @unchecked Sendable {
    private let bodyRequest = VNDetectHumanBodyPoseRequest()
    private let handRequest: VNDetectHumanHandPoseRequest = {
        let req = VNDetectHumanHandPoseRequest()
        req.maximumHandCount = 1
        return req
    }()
    private let handFrameCounter = FrameCounter()

    func process(
        sampleBuffer: CMSampleBuffer,
        detectBody: Bool,
        handsFreeEnabled: Bool
    ) throws -> VisionFrameResult? {
        let detectHand = handsFreeEnabled && handFrameCounter.incrementAndCheck(stride: 6)
        guard detectBody || detectHand else { return nil }

        var requests: [VNRequest] = []
        if detectBody { requests.append(bodyRequest) }
        if detectHand { requests.append(handRequest) }

        let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, orientation: .up, options: [:])
        try handler.perform(requests)

        let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]? = detectBody
            ? extractBodyJoints()
            : nil

        let isOpenPalmDetected: Bool? = detectHand
            ? (handRequest.results?.first.map(Self.isOpenPalm(observation:)) ?? false)
            : nil

        return VisionFrameResult(joints: joints, isOpenPalmDetected: isOpenPalmDetected)
    }

    static func isOpenPalm(observation: VNHumanHandPoseObservation) -> Bool {
        guard let recognized = try? observation.recognizedPoints(.all) else { return false }
        let samples = recognized.mapValues { HandJointSample(location: $0.location, confidence: $0.confidence) }
        return HandsFreeOpenPalmDetector.isOpenPalm(points: samples)
    }

    private func extractBodyJoints() -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        guard let body = bodyRequest.results?.first,
              let recognizedPoints = try? body.recognizedPoints(.all) else {
            return [:]
        }

        var normalizedJoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        for (key, point) in recognizedPoints where point.confidence > 0.2 {
            normalizedJoints[key] = CGPoint(x: point.location.x, y: 1.0 - point.location.y)
        }
        return normalizedJoints
    }
}

// MARK: - CameraDelegate

nonisolated final class CameraDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let handsFreeBox: AtomicBoolBox
    private let onUpdate: @Sendable (VisionFrameResult) -> Void
    private let bodyFrameCounter = FrameCounter()
    private let visionProcessor = VisionProcessor()

    init(
        handsFreeBox: AtomicBoolBox,
        onUpdate: @escaping @Sendable (VisionFrameResult) -> Void
    ) {
        self.handsFreeBox = handsFreeBox
        self.onUpdate = onUpdate
        super.init()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let detectBody = bodyFrameCounter.incrementAndCheck(stride: 2)
        let handsFreeEnabled = handsFreeBox.value

        do {
            if let result = try visionProcessor.process(
                sampleBuffer: sampleBuffer,
                detectBody: detectBody,
                handsFreeEnabled: handsFreeEnabled
            ) {
                onUpdate(result)
            }
        } catch {
            if (error as NSError).code != -10810 {
                print("⚠️ Vision request failed: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - CameraPreview

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    class VideoPreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> VideoPreviewView {
        let view = VideoPreviewView()
        view.videoPreviewLayer?.session = session
        view.videoPreviewLayer?.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: VideoPreviewView, context: Context) {}
}
