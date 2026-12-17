import Foundation
import Vision
import CoreGraphics

// MARK: - Hands-Free Hold Tracker

nonisolated struct HandsFreeHoldTracker: Sendable {
    let holdDuration: TimeInterval
    let cooldownDuration: TimeInterval

    private var holdStartDate: Date?
    private var cooldownUntilDate: Date?

    init(holdDuration: TimeInterval = 1.2, cooldownDuration: TimeInterval = 2.0) {
        self.holdDuration = max(0.1, holdDuration)
        self.cooldownDuration = max(0, cooldownDuration)
    }

    mutating func update(isOpenPalmDetected: Bool, at now: Date = Date()) -> (progress: Double, didTrigger: Bool) {
        if let cooldownUntil = cooldownUntilDate, cooldownUntil.timeIntervalSince(now) > 1e-5 {
            holdStartDate = nil
            return (0, false)
        }
        cooldownUntilDate = nil

        guard isOpenPalmDetected else {
            holdStartDate = nil
            return (0, false)
        }

        guard let start = holdStartDate else {
            holdStartDate = now
            return (0, false)
        }

        let elapsed = max(0, now.timeIntervalSince(start))
        if elapsed + 1e-5 >= holdDuration {
            holdStartDate = nil
            cooldownUntilDate = now.addingTimeInterval(cooldownDuration)
            return (0, true)
        }

        return (min(1.0, elapsed / holdDuration), false)
    }

    mutating func reset() {
        holdStartDate = nil
        cooldownUntilDate = nil
    }
}

// MARK: - Hands-Free Open Palm Geometry

nonisolated struct HandJointSample: Sendable {
    let location: CGPoint
    let confidence: Float
}

nonisolated enum HandsFreeOpenPalmDetector {
    static let minimumConfidence: Float = 0.35
    static let minimumExtendedFingers = 4
    static let minimumPalmSpan: CGFloat = 0.14

    static func isOpenPalm(
        points: [VNHumanHandPoseObservation.JointName: HandJointSample],
        aspectRatio: CGFloat = 1.0
    ) -> Bool {
        guard let wrist = points[.wrist], wrist.confidence >= minimumConfidence else {
            return false
        }
        let scaleX = aspectRatio > 0 ? aspectRatio : 1.0

        let fingers: [(tip: VNHumanHandPoseObservation.JointName, pip: VNHumanHandPoseObservation.JointName)] = [
            (.indexTip, .indexPIP),
            (.middleTip, .middlePIP),
            (.ringTip, .ringPIP),
            (.littleTip, .littlePIP)
        ]

        var extendedCount = 0
        var maxFingerSpan: CGFloat = 0
        for (tipName, pipName) in fingers {
            guard let tip = points[tipName], tip.confidence >= minimumConfidence,
                  let pip = points[pipName], pip.confidence >= minimumConfidence else {
                continue
            }
            let tipDist = hypot((tip.location.x - wrist.location.x) * scaleX, tip.location.y - wrist.location.y)
            let pipDist = hypot((pip.location.x - wrist.location.x) * scaleX, pip.location.y - wrist.location.y)
            if tip.location.y > wrist.location.y,
               tip.location.y > pip.location.y,
               tipDist > pipDist * 1.15 {
                extendedCount += 1
                maxFingerSpan = max(maxFingerSpan, tipDist)
            }
        }

        if let thumbTip = points[.thumbTip], thumbTip.confidence >= minimumConfidence,
           let thumbIP = points[.thumbIP], thumbIP.confidence >= minimumConfidence {
            let tipDist = hypot((thumbTip.location.x - wrist.location.x) * scaleX, thumbTip.location.y - wrist.location.y)
            let ipDist = hypot((thumbIP.location.x - wrist.location.x) * scaleX, thumbIP.location.y - wrist.location.y)
            if thumbTip.location.y > wrist.location.y, tipDist > ipDist * 1.1 {
                extendedCount += 1
            }
        }

        return extendedCount >= minimumExtendedFingers && maxFingerSpan >= minimumPalmSpan
    }
}

// MARK: - Thread-Safe Flag & Frame Result

nonisolated final class AtomicBoolBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Bool

    init(_ initialValue: Bool) {
        self.storage = initialValue
    }

    var value: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            storage = newValue
        }
    }
}

nonisolated final class AtomicUInt64Box: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: UInt64

    init(_ initialValue: UInt64 = 0) {
        self.storage = initialValue
    }

    var value: UInt64 {
        get {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            storage = newValue
        }
    }
}

nonisolated struct VisionFrameResult: Sendable {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]?
    let jointConfidences: [VNHumanBodyPoseObservation.JointName: Float]?
    let isOpenPalmDetected: Bool?
    let videoAspectRatio: CGFloat?

    init(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint]?,
        jointConfidences: [VNHumanBodyPoseObservation.JointName: Float]? = nil,
        isOpenPalmDetected: Bool?,
        videoAspectRatio: CGFloat? = nil
    ) {
        self.joints = joints
        self.jointConfidences = jointConfidences
        self.isOpenPalmDetected = isOpenPalmDetected
        self.videoAspectRatio = videoAspectRatio
    }
}
