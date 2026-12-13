internal import SwiftUI
@preconcurrency import AVFoundation
import Vision
import Observation

// MARK: - CameraManager

@MainActor
@Observable
final class CameraManager {
    var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    var isAuthorized = false
    var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    var isSimulator = false

    let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.yoga1.sessionQueue", qos: .userInitiated)
    private let cameraQueue = DispatchQueue(label: "com.yoga1.cameraQueue", qos: .userInitiated)
    private var cameraDelegate: CameraDelegate?

    init() {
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
        let delegate = CameraDelegate { [weak self] newJoints in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.joints = smoother.smooth(newJoints)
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
        let captureSession = session
        sessionQueue.async {
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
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

    func process(sampleBuffer: CMSampleBuffer) throws -> [VNHumanBodyPoseObservation.JointName: CGPoint] {
        let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, orientation: .up, options: [:])
        try handler.perform([bodyRequest])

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
    private let onUpdate: @Sendable ([VNHumanBodyPoseObservation.JointName: CGPoint]) -> Void
    private let bodyFrameCounter = FrameCounter()
    private let visionProcessor = VisionProcessor()

    init(onUpdate: @escaping @Sendable ([VNHumanBodyPoseObservation.JointName: CGPoint]) -> Void) {
        self.onUpdate = onUpdate
        super.init()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard bodyFrameCounter.incrementAndCheck(stride: 2) else { return }

        do {
            let joints = try visionProcessor.process(sampleBuffer: sampleBuffer)
            onUpdate(joints)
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

// MARK: - PoseOverlayView

struct PoseOverlayView: View {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]

    private static let lines: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)] = [
        (.neck, .leftShoulder), (.neck, .rightShoulder), (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip), (.leftHip, .rightHip),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
        (.neck, .nose), (.nose, .leftEye), (.nose, .rightEye),
        (.leftEye, .leftEar), (.rightEye, .rightEar)
    ]

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Path { path in
                    for line in Self.lines {
                        if let p1 = joints[line.0], let p2 = joints[line.1] {
                            path.move(to: CGPoint(x: p1.x * geometry.size.width,
                                                  y: p1.y * geometry.size.height))
                            path.addLine(to: CGPoint(x: p2.x * geometry.size.width,
                                                     y: p2.y * geometry.size.height))
                        }
                    }
                }
                .stroke(Color.mint.opacity(0.9),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                .shadow(color: .mint, radius: 4)

                ForEach(Array(joints.keys), id: \.self) { key in
                    if let point = joints[key] {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                            .shadow(color: .mint, radius: 6)
                            .position(x: point.x * geometry.size.width,
                                      y: point.y * geometry.size.height)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}
