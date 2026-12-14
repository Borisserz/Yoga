import Foundation
import Vision
import CoreGraphics

// MARK: - Geometry Utils

extension CGPoint {
    func angle(to p2: CGPoint, p3: CGPoint) -> CGFloat {
        // Angle at vertex p2 formed by points self (p1) and p3.
        let vector1 = CGVector(dx: self.x - p2.x, dy: self.y - p2.y)
        let vector2 = CGVector(dx: p3.x - p2.x, dy: p3.y - p2.y)

        let angle1 = atan2(vector1.dy, vector1.dx)
        let angle2 = atan2(vector2.dy, vector2.dx)
        var angle = abs(angle1 - angle2) * 180 / .pi
        if angle > 180 {
            angle = 360 - angle
        }
        return angle
    }
}

// MARK: - Tolerance & Diagnostics

typealias PoseJointMap = [VNHumanBodyPoseObservation.JointName: CGPoint]

enum PoseToleranceLevel: String, CaseIterable, Sendable {
    case beginner
    case intermediate
    case advanced

    var anglePaddingDegrees: CGFloat {
        switch self {
        case .beginner: 8
        case .intermediate: 0
        case .advanced: -5
        }
    }

    var offsetPadding: CGFloat {
        switch self {
        case .beginner: 0.03
        case .intermediate: 0
        case .advanced: -0.02
        }
    }

    static func from(levelKey: String) -> PoseToleranceLevel {
        switch levelKey {
        case "onb.level.advanced": .advanced
        case "onb.level.intermediate": .intermediate
        default: .beginner
        }
    }
}

enum JointAccuracy: String, Sendable {
    case good
    case adjust
    case off

    var weight: Double {
        switch self {
        case .good: 1.0
        case .adjust: 0.5
        case .off: 0.1
        }
    }

    var severity: Int {
        switch self {
        case .good: 0
        case .adjust: 1
        case .off: 2
        }
    }
}

struct AngleArcDiagnostic: Equatable, Sendable {
    let from: VNHumanBodyPoseObservation.JointName
    let vertex: VNHumanBodyPoseObservation.JointName
    let to: VNHumanBodyPoseObservation.JointName
    let degrees: CGFloat
    let targetMin: CGFloat
    let targetMax: CGFloat
    let status: JointAccuracy
}

struct PoseAnalysisResult: Sendable {
    let isCorrect: Bool
    let accuracy: Double
    let feedback: String
    let jointStates: [VNHumanBodyPoseObservation.JointName: JointAccuracy]
    let primaryAngle: AngleArcDiagnostic?
}

// MARK: - Pose Analyzer Protocol

protocol YogaPoseAlgorithm: Sendable {
    var targetPoseName: String { get }
    /// `false` when live joint heuristics are not implemented for this pose.
    var supportsLiveFormCheck: Bool { get }
    func analyze(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> (isCorrect: Bool, feedback: String)
    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult
}

extension YogaPoseAlgorithm {
    var supportsLiveFormCheck: Bool { true }

    func analyze(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> (isCorrect: Bool, feedback: String) {
        let detailed = analyzeDetailed(joints: joints, tolerance: .intermediate)
        return (detailed.isCorrect, detailed.feedback)
    }
}

// MARK: - Side Resolution Helper

/// A consistent set of joints for one side of the body. Side-on poses are
/// analysed using whichever side the Vision request detected most completely,
/// so the coach works regardless of which way the user faces the camera.
struct SidePoints: Sendable {
    let names: SideJointNames
    let shoulder: CGPoint
    let elbow: CGPoint
    let wrist: CGPoint
    let hip: CGPoint
    let knee: CGPoint
    let ankle: CGPoint
}

struct SideLegTorsoPoints: Sendable {
    let names: SideJointNames
    let shoulderName: VNHumanBodyPoseObservation.JointName
    let shoulder: CGPoint
    let hip: CGPoint
    let knee: CGPoint
    let ankle: CGPoint
}

struct SideLegPoints: Sendable {
    let names: SideJointNames
    let hip: CGPoint
    let knee: CGPoint
    let ankle: CGPoint
}

struct BilateralLegPoints: Sendable {
    let lHip, rHip, lKnee, rKnee, lAnkle, rAnkle: CGPoint

    var leftKneeAngle: CGFloat { lHip.angle(to: lKnee, p3: lAnkle) }
    var rightKneeAngle: CGFloat { rHip.angle(to: rKnee, p3: rAnkle) }
    var stanceWidth: CGFloat { abs(lAnkle.x - rAnkle.x) }
}

/// Side-specific Vision joint names for bilateral resolution.
struct SideJointNames: Sendable {
    let shoulder: VNHumanBodyPoseObservation.JointName
    let elbow: VNHumanBodyPoseObservation.JointName
    let wrist: VNHumanBodyPoseObservation.JointName
    let hip: VNHumanBodyPoseObservation.JointName
    let knee: VNHumanBodyPoseObservation.JointName
    let ankle: VNHumanBodyPoseObservation.JointName

    static let left = SideJointNames(
        shoulder: .leftShoulder, elbow: .leftElbow, wrist: .leftWrist,
        hip: .leftHip, knee: .leftKnee, ankle: .leftAnkle
    )
    static let right = SideJointNames(
        shoulder: .rightShoulder, elbow: .rightElbow, wrist: .rightWrist,
        hip: .rightHip, knee: .rightKnee, ankle: .rightAnkle
    )
}

/// Returns the most complete body side (left preferred, right as fallback).
func bestSide(_ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> SidePoints? {
    resolveSide { names in
        guard let sh = joints[names.shoulder], let el = joints[names.elbow], let wr = joints[names.wrist],
              let hp = joints[names.hip], let kn = joints[names.knee], let an = joints[names.ankle] else { return nil }
        return SidePoints(names: names, shoulder: sh, elbow: el, wrist: wr, hip: hp, knee: kn, ankle: an)
    }
}

/// Returns shoulder-hip-knee-ankle for the preferred visible side.
func bestLegTorso(_ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> SideLegTorsoPoints? {
    resolveSide { names in
        guard let sh = joints[names.shoulder], let hp = joints[names.hip],
              let kn = joints[names.knee], let an = joints[names.ankle] else { return nil }
        return SideLegTorsoPoints(
            names: names, shoulderName: names.shoulder,
            shoulder: sh, hip: hp, knee: kn, ankle: an
        )
    }
}

/// Returns hip-knee-ankle for the preferred visible side.
func bestLeg(_ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> SideLegPoints? {
    resolveSide { names in
        guard let hp = joints[names.hip], let kn = joints[names.knee], let an = joints[names.ankle] else { return nil }
        return SideLegPoints(names: names, hip: hp, knee: kn, ankle: an)
    }
}

/// Picks whichever visible leg has the smaller hip-knee-ankle bend angle (ideal for asymmetric poses).
func bestBentLeg(_ joints: PoseJointMap) -> SideLegPoints? {
    let extract: (SideJointNames) -> SideLegPoints? = { names in
        guard let hp = joints[names.hip], let kn = joints[names.knee], let an = joints[names.ankle] else { return nil }
        return SideLegPoints(names: names, hip: hp, knee: kn, ankle: an)
    }
    switch (extract(.left), extract(.right)) {
    case let (left?, right?):
        let leftAngle = left.hip.angle(to: left.knee, p3: left.ankle)
        let rightAngle = right.hip.angle(to: right.knee, p3: right.ankle)
        return leftAngle <= rightAngle ? left : right
    case let (left?, nil):
        return left
    case let (nil, right?):
        return right
    case (nil, nil):
        return nil
    }
}

/// Picks the most bent visible leg paired with its same-side (or opposite-fallback) shoulder.
func bestBentLegTorso(_ joints: PoseJointMap) -> SideLegTorsoPoints? {
    guard let leg = bestBentLeg(joints) else { return nil }
    let other: SideJointNames = leg.names.hip == .leftHip ? .right : .left
    let sameShoulder = joints[leg.names.shoulder]
    guard let shoulder = sameShoulder ?? joints[other.shoulder] else { return nil }
    return SideLegTorsoPoints(
        names: leg.names,
        shoulderName: sameShoulder != nil ? leg.names.shoulder : other.shoulder,
        shoulder: shoulder, hip: leg.hip, knee: leg.knee, ankle: leg.ankle
    )
}

/// Returns hip-knee-ankle points for both legs when both are visible.
func resolveTwoLegs(_ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> BilateralLegPoints? {
    guard let lHip = joints[.leftHip], let rHip = joints[.rightHip],
          let lKnee = joints[.leftKnee], let rKnee = joints[.rightKnee],
          let lAnkle = joints[.leftAnkle], let rAnkle = joints[.rightAnkle] else { return nil }
    return BilateralLegPoints(lHip: lHip, rHip: rHip, lKnee: lKnee, rKnee: rKnee, lAnkle: lAnkle, rAnkle: rAnkle)
}

/// Resolves a pose-specific subset of side joints, preferring the left side with right-side fallback.
func resolveSide<T>(_ extract: (SideJointNames) -> T?) -> T? {
    extract(.left) ?? extract(.right)
}

// MARK: - Shared Evaluation Helper

struct PoseEvaluationBuilder {
    private(set) var jointStates: [VNHumanBodyPoseObservation.JointName: JointAccuracy] = [:]
    private(set) var primaryAngle: AngleArcDiagnostic?
    private(set) var firstFailureFeedback: String?

    static func missingJoints(feedback: String) -> PoseAnalysisResult {
        PoseAnalysisResult(
            isCorrect: false,
            accuracy: 0,
            feedback: feedback,
            jointStates: [:],
            primaryAngle: nil
        )
    }

    mutating func checkAngle(
        from: VNHumanBodyPoseObservation.JointName,
        vertex: VNHumanBodyPoseObservation.JointName,
        to: VNHumanBodyPoseObservation.JointName,
        degrees: CGFloat,
        min targetMin: CGFloat = 0,
        max targetMax: CGFloat = 180,
        failBelow: String? = nil,
        failAbove: String? = nil,
        isPrimary: Bool = false
    ) {
        let low = Swift.min(targetMin, targetMax)
        let high = Swift.max(targetMin, targetMax)
        let status: JointAccuracy

        if degrees < low {
            status = (low - degrees <= 12) ? .adjust : .off
            if firstFailureFeedback == nil { firstFailureFeedback = failBelow ?? failAbove }
        } else if degrees > high {
            status = (degrees - high <= 12) ? .adjust : .off
            if firstFailureFeedback == nil { firstFailureFeedback = failAbove ?? failBelow }
        } else {
            status = .good
        }

        record(joints: [from, vertex, to], status: status)
        if isPrimary || primaryAngle == nil {
            primaryAngle = AngleArcDiagnostic(
                from: from, vertex: vertex, to: to,
                degrees: degrees, targetMin: low, targetMax: high, status: status
            )
        }
    }

    mutating func checkCondition(
        _ passed: Bool,
        joints: [VNHumanBodyPoseObservation.JointName],
        nearPass: Bool = false,
        feedback: String
    ) {
        let status: JointAccuracy = passed ? .good : (nearPass ? .adjust : .off)
        record(joints: joints, status: status)
        if !passed && firstFailureFeedback == nil {
            firstFailureFeedback = feedback
        }
    }

    func build(successFeedback: String) -> PoseAnalysisResult {
        let isCorrect = firstFailureFeedback == nil
        let accuracy: Double
        if jointStates.isEmpty {
            accuracy = isCorrect ? 1.0 : 0.0
        } else {
            let total = jointStates.values.reduce(0.0) { $0 + $1.weight }
            accuracy = Swift.min(1.0, Swift.max(0.0, total / Double(jointStates.count)))
        }
        return PoseAnalysisResult(
            isCorrect: isCorrect,
            accuracy: accuracy,
            feedback: firstFailureFeedback ?? successFeedback,
            jointStates: jointStates,
            primaryAngle: primaryAngle
        )
    }

    private mutating func record(
        joints: [VNHumanBodyPoseObservation.JointName],
        status: JointAccuracy
    ) {
        for joint in joints {
            if let existing = jointStates[joint], existing.severity >= status.severity {
                continue
            }
            jointStates[joint] = status
        }
    }
}
