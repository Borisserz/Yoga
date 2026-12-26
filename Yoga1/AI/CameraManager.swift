internal import SwiftUI
@preconcurrency import AVFoundation
import CoreImage
import UIKit
import Vision
import Observation

// MARK: - CameraManager

@MainActor
@Observable
final class CameraManager {
    static let handsFreeDefaultsKey = "yoga_camera_handsfree_v1"

    var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    private(set) var jointConfidences: [VNHumanBodyPoseObservation.JointName: Float] = [:]
    var isAuthorized = false
    var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    var isSimulator = false
    var cameraSetupError = false
    var isInterrupted = false
    private(set) var cameraPosition: AVCaptureDevice.Position = .front
    private(set) var videoAspectRatio: CGFloat = 9.0 / 16.0

    var canSwitchCamera: Bool {
        guard !isSimulator else { return false }
        let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        return front != nil && back != nil
    }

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
    private let smoother = JointSmoother(alpha: 0.3)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.yoga1.sessionQueue", qos: .userInitiated)
    private let cameraQueue = DispatchQueue(label: "com.yoga1.cameraQueue", qos: .userInitiated)
    private var cameraDelegate: CameraDelegate?
    private let sessionConfigLock = NSLock()
    @ObservationIgnored nonisolated(unsafe) private var isSessionConfigured = false
    @ObservationIgnored nonisolated(unsafe) private var observerTokens: [NSObjectProtocol] = []
    @ObservationIgnored private var currentVideoDevice: AVCaptureDevice?
    @ObservationIgnored private weak var attachedPreviewLayer: AVCaptureVideoPreviewLayer?
    @ObservationIgnored private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    @ObservationIgnored nonisolated(unsafe) private var previewRotationObservation: NSKeyValueObservation?
    @ObservationIgnored nonisolated(unsafe) private var captureRotationObservation: NSKeyValueObservation?
    @ObservationIgnored private var sessionGeneration: UInt64 = 0
    @ObservationIgnored private let generationBox = AtomicUInt64Box(0)
    @ObservationIgnored private var isStopped = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedHandsFree = defaults.object(forKey: Self.handsFreeDefaultsKey) as? Bool ?? false
        self.handsFreeEnabled = savedHandsFree
        self.handsFreeBox = AtomicBoolBox(savedHandsFree)
        #if targetEnvironment(simulator)
        isSimulator = true
        #endif
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {
        observerTokens.forEach { NotificationCenter.default.removeObserver($0) }
        previewRotationObservation?.invalidate()
        captureRotationObservation?.invalidate()
        let captureSession = session
        let output = videoOutput
        sessionQueue.async {
            output.setSampleBufferDelegate(nil, queue: nil)
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    @discardableResult
    private func advanceSessionGeneration() -> UInt64 {
        sessionGeneration &+= 1
        generationBox.value = sessionGeneration
        return sessionGeneration
    }

    func advanceSessionGenerationForTesting() -> UInt64 {
        advanceSessionGeneration()
    }

    func processVisionResultForTesting(_ result: VisionFrameResult, generation: UInt64) {
        guard !isStopped, sessionGeneration == generation else { return }
        handleVisionResult(result)
    }

    func resetHandsFreeTracker() {
        handsFreeTracker.reset()
        handHoldProgress = 0
    }

    /// Captures the next live camera frame on-device for the private Flexibility Progress Tracker.
    func captureCurrentFrameSnapshot(_ completion: @escaping @MainActor (UIImage?) -> Void) {
        guard !isSimulator, isAuthorized, let delegate = cameraDelegate else {
            completion(nil)
            return
        }
        delegate.requestSingleFrameCapture { cgImage in
            Task { @MainActor in
                completion(cgImage.map { UIImage(cgImage: $0) })
            }
        }
    }

    func attachPreviewLayer(_ layer: AVCaptureVideoPreviewLayer) {
        attachedPreviewLayer = layer
        if let device = currentVideoDevice {
            configureRotationCoordinator(for: device, previewLayer: layer)
        }
    }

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
            let generation = sessionGeneration
            isStopped = false
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self, !self.isStopped, self.sessionGeneration == generation else { return }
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

    func resumeSessionIfNeeded() {
        guard isAuthorized, !isSimulator else { return }
        setupSession()
    }

    func switchCamera() {
        guard isAuthorized, !isSimulator else { return }
        let configured = sessionConfigLock.withLock { isSessionConfigured }
        guard configured else { return }
        let nextPosition: AVCaptureDevice.Position = (cameraPosition == .front) ? .back : .front
        guard let targetDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: nextPosition),
              let newInput = try? AVCaptureDeviceInput(device: targetDevice) else {
            return
        }

        let generation = advanceSessionGeneration()
        cameraPosition = nextPosition
        currentVideoDevice = targetDevice
        smoother.reset()
        joints = [:]
        jointConfidences = [:]
        handsFreeTracker.reset()
        handHoldProgress = 0
        HapticsManager.shared.playLightImpact()

        let captureSession = session
        let output = videoOutput
        sessionQueue.async { [weak self] in
            captureSession.beginConfiguration()
            let previousInputs = captureSession.inputs
            let previousDevice = (previousInputs.first as? AVCaptureDeviceInput)?.device
            for existing in previousInputs {
                captureSession.removeInput(existing)
            }
            if captureSession.canAddInput(newInput) {
                captureSession.addInput(newInput)
                Self.configureVideoDevice(targetDevice)
                if let connection = output.connection(with: .video) {
                    if connection.isVideoRotationAngleSupported(90) {
                        connection.videoRotationAngle = 90
                    }
                    if connection.isVideoMirroringSupported {
                        connection.automaticallyAdjustsVideoMirroring = false
                        connection.isVideoMirrored = (nextPosition == .front)
                    }
                }
                captureSession.commitConfiguration()
                Task { @MainActor [weak self] in
                    guard let self, !self.isStopped, self.sessionGeneration == generation else { return }
                    self.configureRotationCoordinator(for: targetDevice, previewLayer: self.attachedPreviewLayer)
                }
            } else {
                var restored = false
                for existing in previousInputs where captureSession.canAddInput(existing) {
                    captureSession.addInput(existing)
                    restored = true
                }
                captureSession.commitConfiguration()
                Task { @MainActor [weak self] in
                    guard let self, self.sessionGeneration == generation else { return }
                    if restored {
                        let fallbackPosition: AVCaptureDevice.Position = (nextPosition == .front) ? .back : .front
                        self.cameraPosition = fallbackPosition
                        self.currentVideoDevice = previousDevice
                        if let previousDevice {
                            self.configureRotationCoordinator(for: previousDevice, previewLayer: self.attachedPreviewLayer)
                        }
                    } else {
                        self.cameraSetupError = true
                    }
                }
            }
        }
    }

    private func setupSession() {
        registerSessionObserversIfNeeded()
        isStopped = false
        cameraSetupError = false
        advanceSessionGeneration()
        let captureSession = session
        let output = videoOutput
        let camQueue = cameraQueue
        let requestedPosition = cameraPosition

        let delegate: CameraDelegate
        if let existing = cameraDelegate {
            delegate = existing
        } else {
            let created = CameraDelegate(handsFreeBox: handsFreeBox, generationBox: generationBox) { [weak self] result, frameGeneration in
                Task { @MainActor [weak self] in
                    guard let self, !self.isStopped, self.sessionGeneration == frameGeneration else { return }
                    self.handleVisionResult(result)
                }
            }
            self.cameraDelegate = created
            delegate = created
        }

        sessionQueue.async { [weak self] in
            guard let self else { return }
            let alreadyConfigured = self.sessionConfigLock.withLock { self.isSessionConfigured }
            if !alreadyConfigured {
                captureSession.beginConfiguration()
                captureSession.sessionPreset = .hd1280x720

                let resolvedPosition: AVCaptureDevice.Position
                let resolvedDevice: AVCaptureDevice?
                if let primary = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: requestedPosition) {
                    resolvedPosition = requestedPosition
                    resolvedDevice = primary
                } else {
                    let fallbackPos: AVCaptureDevice.Position = (requestedPosition == .front) ? .back : .front
                    resolvedPosition = fallbackPos
                    resolvedDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: fallbackPos)
                }

                guard let videoDevice = resolvedDevice,
                      let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
                      captureSession.canAddInput(videoInput) else {
                    captureSession.commitConfiguration()
                    Task { @MainActor [weak self] in
                        self?.cameraSetupError = true
                    }
                    return
                }

                Self.configureVideoDevice(videoDevice)
                captureSession.addInput(videoInput)

                output.alwaysDiscardsLateVideoFrames = true
                if captureSession.canAddOutput(output) {
                    captureSession.addOutput(output)
                    if let connection = output.connection(with: .video) {
                        if connection.isVideoRotationAngleSupported(90) {
                            connection.videoRotationAngle = 90
                        }
                        if connection.isVideoMirroringSupported {
                            connection.automaticallyAdjustsVideoMirroring = false
                            connection.isVideoMirrored = (resolvedPosition == .front)
                        }
                    }
                }

                captureSession.commitConfiguration()
                self.sessionConfigLock.withLock {
                    self.isSessionConfigured = true
                }
                Task { @MainActor [weak self] in
                    guard let self, !self.isStopped else { return }
                    self.cameraPosition = resolvedPosition
                    self.currentVideoDevice = videoDevice
                    self.configureRotationCoordinator(for: videoDevice, previewLayer: self.attachedPreviewLayer)
                }
            }

            output.setSampleBufferDelegate(delegate, queue: camQueue)
            if !captureSession.isRunning {
                captureSession.startRunning()
            }
        }
    }

    func stopSession() {
        isStopped = true
        advanceSessionGeneration()
        previewRotationObservation?.invalidate()
        previewRotationObservation = nil
        captureRotationObservation?.invalidate()
        captureRotationObservation = nil
        rotationCoordinator = nil

        let output = videoOutput
        let captureSession = session
        handsFreeTracker.reset()
        smoother.reset()
        handHoldProgress = 0
        joints = [:]
        jointConfidences = [:]
        cameraDelegate = nil
        sessionQueue.async {
            output.setSampleBufferDelegate(nil, queue: nil)
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    private func configureRotationCoordinator(
        for device: AVCaptureDevice,
        previewLayer: AVCaptureVideoPreviewLayer?
    ) {
        previewRotationObservation?.invalidate()
        captureRotationObservation?.invalidate()

        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        rotationCoordinator = coordinator

        let applyPreviewAngle: @MainActor (CGFloat) -> Void = { [weak previewLayer] angle in
            guard let connection = previewLayer?.connection,
                  connection.isVideoRotationAngleSupported(angle) else { return }
            connection.videoRotationAngle = angle
        }

        let applyCaptureAngle: @MainActor (CGFloat) -> Void = { [weak self] angle in
            guard let self else { return }
            let output = self.videoOutput
            let isFront = (self.cameraPosition == .front)
            self.sessionQueue.async {
                guard let connection = output.connection(with: .video) else { return }
                if connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = isFront
                }
            }
        }

        applyPreviewAngle(coordinator.videoRotationAngleForHorizonLevelPreview)
        applyCaptureAngle(coordinator.videoRotationAngleForHorizonLevelCapture)

        previewRotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.new]) { _, change in
            guard let angle = change.newValue else { return }
            Task { @MainActor in
                applyPreviewAngle(angle)
            }
        }
        captureRotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.new]) { _, change in
            guard let angle = change.newValue else { return }
            Task { @MainActor in
                applyCaptureAngle(angle)
            }
        }
    }

    nonisolated private static func configureVideoDevice(_ videoDevice: AVCaptureDevice) {
        guard (try? videoDevice.lockForConfiguration()) != nil else { return }
        defer { videoDevice.unlockForConfiguration() }
        if videoDevice.isFocusModeSupported(.continuousAutoFocus) {
            videoDevice.focusMode = .continuousAutoFocus
        }
        if videoDevice.isExposureModeSupported(.continuousAutoExposure) {
            videoDevice.exposureMode = .continuousAutoExposure
        }
        let targetFrameDuration = CMTime(value: 1, timescale: 30)
        let supports30fps = videoDevice.activeFormat.videoSupportedFrameRateRanges.contains {
            $0.minFrameDuration <= targetFrameDuration && targetFrameDuration <= $0.maxFrameDuration
        }
        if supports30fps {
            videoDevice.activeVideoMinFrameDuration = targetFrameDuration
            videoDevice.activeVideoMaxFrameDuration = targetFrameDuration
        }
    }

    private func registerSessionObserversIfNeeded() {
        guard observerTokens.isEmpty else { return }
        let center = NotificationCenter.default
        observerTokens = [
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.isInterrupted = true
                    self?.joints = [:]
                }
            },
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.isInterrupted = false
                }
            },
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.cameraSetupError = true
                    self?.joints = [:]
                }
            }
        ]
    }

    private func handleVisionResult(_ result: VisionFrameResult) {
        if let ratio = result.videoAspectRatio, abs(ratio - videoAspectRatio) > 0.005 {
            videoAspectRatio = ratio
        }
        if let rawJoints = result.joints {
            joints = smoother.smooth(rawJoints)
        }
        if let confidences = result.jointConfidences {
            jointConfidences = confidences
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
final class JointSmoother {
    private var smoothed: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    private var missedFrames: [VNHumanBodyPoseObservation.JointName: Int] = [:]
    private let alpha: CGFloat
    private let maxMissedFrames: Int

    init(alpha: CGFloat, maxMissedFrames: Int = 3) {
        self.alpha = alpha
        self.maxMissedFrames = max(0, maxMissedFrames)
    }

    nonisolated deinit {}

    func reset() {
        smoothed = [:]
        missedFrames = [:]
    }

    func smooth(_ newJoints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        for (key, newPoint) in newJoints {
            missedFrames[key] = 0
            if let existing = smoothed[key] {
                smoothed[key] = CGPoint(
                    x: existing.x + alpha * (newPoint.x - existing.x),
                    y: existing.y + alpha * (newPoint.y - existing.y)
                )
            } else {
                smoothed[key] = newPoint
            }
        }
        for key in Array(smoothed.keys) where !newJoints.keys.contains(key) {
            let missed = (missedFrames[key] ?? 0) + 1
            if missed > maxMissedFrames {
                smoothed.removeValue(forKey: key)
                missedFrames.removeValue(forKey: key)
            } else {
                missedFrames[key] = missed
            }
        }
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

        let extracted = detectBody ? extractBodyJoints() : nil

        let aspectRatio: CGFloat? = {
            guard let desc = CMSampleBufferGetFormatDescription(sampleBuffer) else { return nil }
            let dims = CMVideoFormatDescriptionGetDimensions(desc)
            guard dims.width > 0 && dims.height > 0 else { return nil }
            return CGFloat(dims.width) / CGFloat(dims.height)
        }()

        let isOpenPalmDetected: Bool? = detectHand
            ? (handRequest.results?.first.map { Self.isOpenPalm(observation: $0, aspectRatio: aspectRatio ?? 1.0) } ?? false)
            : nil

        return VisionFrameResult(
            joints: extracted?.joints,
            jointConfidences: extracted?.confidences,
            isOpenPalmDetected: isOpenPalmDetected,
            videoAspectRatio: aspectRatio
        )
    }

    static func isOpenPalm(observation: VNHumanHandPoseObservation, aspectRatio: CGFloat = 1.0) -> Bool {
        guard let recognized = try? observation.recognizedPoints(.all) else { return false }
        let samples = recognized.mapValues { HandJointSample(location: $0.location, confidence: $0.confidence) }
        return HandsFreeOpenPalmDetector.isOpenPalm(points: samples, aspectRatio: aspectRatio)
    }

    private func extractBodyJoints() -> (
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        confidences: [VNHumanBodyPoseObservation.JointName: Float]
    ) {
        guard let body = bodyRequest.results?.first,
              let recognizedPoints = try? body.recognizedPoints(.all) else {
            return ([:], [:])
        }

        var normalizedJoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        var confidences: [VNHumanBodyPoseObservation.JointName: Float] = [:]
        for (key, point) in recognizedPoints where point.confidence > 0.2 {
            normalizedJoints[key] = CGPoint(x: point.location.x, y: 1.0 - point.location.y)
            confidences[key] = point.confidence
        }
        return (normalizedJoints, confidences)
    }
}

// MARK: - CameraDelegate

nonisolated final class CameraDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let handsFreeBox: AtomicBoolBox
    private let generationBox: AtomicUInt64Box
    private let onUpdate: @Sendable (VisionFrameResult, UInt64) -> Void
    private let bodyFrameCounter = FrameCounter()
    private let visionProcessor = VisionProcessor()
    private let processingLock = NSLock()
    private var isProcessingFrame = false
    private let captureLock = NSLock()
    private var pendingCapture: (@Sendable (CGImage?) -> Void)?
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    func requestSingleFrameCapture(_ handler: @escaping @Sendable (CGImage?) -> Void) {
        captureLock.withLock {
            pendingCapture = handler
        }
    }

    init(
        handsFreeBox: AtomicBoolBox,
        generationBox: AtomicUInt64Box = AtomicUInt64Box(0),
        onUpdate: @escaping @Sendable (VisionFrameResult, UInt64) -> Void
    ) {
        self.handsFreeBox = handsFreeBox
        self.generationBox = generationBox
        self.onUpdate = onUpdate
        super.init()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let shouldProcess = processingLock.withLock { () -> Bool in
            if isProcessingFrame { return false }
            isProcessingFrame = true
            return true
        }
        guard shouldProcess else { return }
        defer {
            processingLock.withLock { isProcessingFrame = false }
        }

        let captureHandler = captureLock.withLock { () -> (@Sendable (CGImage?) -> Void)? in
            let current = pendingCapture
            pendingCapture = nil
            return current
        }
        if let captureHandler {
            let renderedCG: CGImage? = autoreleasepool {
                guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }
                let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
                return ciContext.createCGImage(ciImage, from: ciImage.extent)
            }
            captureHandler(renderedCG)
        }

        let bodyStride: Int
        switch ProcessInfo.processInfo.thermalState {
        case .critical:
            bodyStride = 6
        case .serious:
            bodyStride = 4
        default:
            bodyStride = ProcessInfo.processInfo.isLowPowerModeEnabled ? 4 : 2
        }
        let detectBody = bodyFrameCounter.incrementAndCheck(stride: bodyStride)
        let handsFreeEnabled = handsFreeBox.value
        let frameGeneration = generationBox.value

        autoreleasepool {
            do {
                if let result = try visionProcessor.process(
                    sampleBuffer: sampleBuffer,
                    detectBody: detectBody,
                    handsFreeEnabled: handsFreeEnabled
                ) {
                    onUpdate(result, frameGeneration)
                }
            } catch {
                if (error as NSError).code != -10810 {
                    #if DEBUG
                    print("⚠️ Vision request failed: \(error.localizedDescription)")
                    #endif
                }
            }
        }
    }
}

// MARK: - CameraPreview

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    var onPreviewLayerReady: ((AVCaptureVideoPreviewLayer) -> Void)?

    class VideoPreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> VideoPreviewView {
        let view = VideoPreviewView()
        view.videoPreviewLayer?.session = session
        view.videoPreviewLayer?.videoGravity = .resizeAspectFill
        if let layer = view.videoPreviewLayer {
            onPreviewLayerReady?(layer)
        }
        return view
    }

    func updateUIView(_ uiView: VideoPreviewView, context: Context) {}

    static func dismantleUIView(_ uiView: VideoPreviewView, coordinator: ()) {
        uiView.videoPreviewLayer?.session = nil
    }
}
