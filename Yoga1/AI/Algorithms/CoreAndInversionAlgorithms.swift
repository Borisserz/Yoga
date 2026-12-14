import Foundation
import Vision
import CoreGraphics

// MARK: - Downward Dog (Adho Mukha Svanasana)

struct DownwardDogAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "downward_dog"

    private struct Side {
        let names: SideJointNames
        let wrist, shoulder, hip, ankle: CGPoint
    }

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        let resolved: Side? = resolveSide { names in
            guard let wr = joints[names.wrist], let sh = joints[names.shoulder],
                  let hp = joints[names.hip], let an = joints[names.ankle] else { return nil }
            return Side(names: names, wrist: wr, shoulder: sh, hip: hp, ankle: an)
        }
        guard let s = resolved else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Turn sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        var eval = PoseEvaluationBuilder()

        let hipAngle = s.shoulder.angle(to: s.hip, p3: s.ankle)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: hipAngle, min: 45 - pad, max: 110 + pad,
            failBelow: String(localized: "Widen your stance, the angle is too sharp"),
            failAbove: String(localized: "Lift your hips higher to sharpen the angle"),
            isPrimary: true
        )

        let armAngle = s.wrist.angle(to: s.shoulder, p3: s.hip)
        eval.checkAngle(
            from: s.names.wrist, vertex: s.names.shoulder, to: s.names.hip,
            degrees: armAngle, min: 150 - pad, max: 180,
            failBelow: String(localized: "Straighten your arms and lengthen your back")
        )
        return eval.build(successFeedback: String(localized: "Perfect downward dog!"))
    }
}

// MARK: - Plank (Phalakasana)

struct PlankAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "plank"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Turn sideways so the camera sees your whole body"))
        }

        let pad = tolerance.anglePaddingDegrees
        let bodyLine = s.shoulder.angle(to: s.hip, p3: s.ankle)
        let dx = s.ankle.x - s.shoulder.x
        let t = abs(dx) < 0.001 ? 0.5 : (s.hip.x - s.shoulder.x) / dx
        let expectedHipY = s.shoulder.y + min(max(t, 0), 1) * (s.ankle.y - s.shoulder.y)
        let hipMsg = s.hip.y > expectedHipY + 0.03
            ? String(localized: "Lift your hips — don't let them sag")
            : String(localized: "Lower your hips — keep your body in one line")

        var eval = PoseEvaluationBuilder()
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: bodyLine, min: 162 - pad, max: 180,
            failBelow: hipMsg, isPrimary: true
        )

        let armAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: armAngle, min: 150 - pad, max: 180,
            failBelow: String(localized: "Straighten your arms, stack shoulders over wrists")
        )
        return eval.build(successFeedback: String(localized: "Strong plank! Hold steady."))
    }
}

// MARK: - Boat (Navasana)

struct BoatAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "boat"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Sit sideways to the camera, in full view"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.ankle.y <= s.hip.y - (0.02 - offPad),
            joints: [s.names.ankle, s.names.hip],
            feedback: String(localized: "Lift your legs off the floor")
        )

        let vAngle = s.shoulder.angle(to: s.hip, p3: s.ankle)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: vAngle, min: 35 - pad, max: 120 + pad,
            failBelow: String(localized: "Open the V a little and lift your chest"),
            failAbove: String(localized: "Lean back and lift into a V shape"),
            isPrimary: true
        )

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 130 - pad, max: 180,
            failBelow: String(localized: "Straighten your legs")
        )
        return eval.build(successFeedback: String(localized: "Strong core — hold the boat!"))
    }
}

// MARK: - Crow (Bakasana)

struct BakasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "bakasana"

    private struct Side {
        let names: SideJointNames
        let wrist, elbow, knee, ankle: CGPoint
    }

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        let resolved: Side? = resolveSide { names in
            guard let wr = joints[names.wrist], let el = joints[names.elbow],
                  let kn = joints[names.knee], let an = joints[names.ankle] else { return nil }
            return Side(names: names, wrist: wr, elbow: el, knee: kn, ankle: an)
        }
        guard let s = resolved else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "The camera must see your full body from the side"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.ankle.y <= s.wrist.y - (0.05 - offPad),
            joints: [s.names.ankle, s.names.wrist],
            feedback: String(localized: "Lift your feet off the floor")
        )

        let kneeElbowDist = hypot(s.knee.x - s.elbow.x, s.knee.y - s.elbow.y)
        eval.checkCondition(
            kneeElbowDist <= 0.2 + offPad,
            joints: [s.names.knee, s.names.elbow],
            nearPass: kneeElbowDist <= 0.26 + offPad,
            feedback: String(localized: "Draw your knees higher toward your armpits")
        )

        let armAngle = s.wrist.angle(to: s.elbow, p3: s.knee)
        eval.checkAngle(
            from: s.names.wrist, vertex: s.names.elbow, to: s.names.knee,
            degrees: armAngle, min: 35 - pad, max: 165 + pad,
            isPrimary: true
        )
        return eval.build(successFeedback: String(localized: "Great balance! You're flying!"))
    }
}

// MARK: - Bridge (Setu Bandhasana)

struct BridgeAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "bridge"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Lie on your back, sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.hip.y <= s.shoulder.y - (0.04 - offPad),
            joints: [s.names.hip, s.names.shoulder],
            feedback: String(localized: "Lift your hips toward the ceiling")
        )

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 0, max: 120 + pad,
            failAbove: String(localized: "Bend your knees, bring your heels closer")
        )

        let line = s.shoulder.angle(to: s.hip, p3: s.knee)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.knee,
            degrees: line, min: 150 - pad, max: 180,
            failBelow: String(localized: "Push your hips higher into a straight line"),
            isPrimary: true
        )
        return eval.build(successFeedback: String(localized: "Strong bridge — lift and breathe."))
    }
}

// MARK: - Camel (Ustrasana)

struct CamelAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "camel"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Kneel sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 0, max: 130 + pad,
            failAbove: String(localized: "Kneel down with hips over your knees"),
            isPrimary: true
        )
        eval.checkCondition(
            s.hip.y <= s.knee.y - (0.12 - offPad),
            joints: [s.names.hip, s.names.knee],
            feedback: String(localized: "Lift your hips and press them forward")
        )
        eval.checkCondition(
            s.shoulder.y <= s.hip.y,
            joints: [s.names.shoulder, s.names.hip],
            feedback: String(localized: "Open your chest and arch back")
        )
        return eval.build(successFeedback: String(localized: "Deep camel — breathe into the stretch."))
    }
}

// MARK: - Cobra (Bhujangasana)

struct CobraAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "cobra"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Lie on your stomach, sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        let lift = s.hip.y - s.shoulder.y
        eval.checkCondition(
            lift >= 0.08 - offPad,
            joints: [s.names.shoulder, s.names.hip],
            nearPass: lift >= 0.04 - offPad,
            feedback: String(localized: "Lift your chest higher into the back bend")
        )
        eval.checkCondition(
            s.hip.y >= s.knee.y - (0.08 + offPad),
            joints: [s.names.hip, s.names.knee],
            feedback: String(localized: "Keep your hips and legs on the mat")
        )

        let armAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: armAngle, min: 0, max: min(180, 176 + pad),
            failAbove: String(localized: "Soften your elbows and relax the shoulders"),
            isPrimary: true
        )
        return eval.build(successFeedback: String(localized: "Beautiful cobra — open the heart."))
    }
}

// MARK: - Sphinx (Salamba Bhujangasana)

struct SphinxAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "sphinx"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Lie on your stomach, sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.hip.y - s.shoulder.y >= 0.06 - offPad,
            joints: [s.names.shoulder, s.names.hip],
            feedback: String(localized: "Lift your chest gently off the mat")
        )
        eval.checkCondition(
            s.hip.y >= s.knee.y - (0.08 + offPad),
            joints: [s.names.hip, s.names.knee],
            feedback: String(localized: "Keep your hips and legs resting on the mat")
        )

        let elbowAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: elbowAngle, min: 60 - pad, max: 130 + pad,
            failBelow: String(localized: "Slide your forearms slightly forward"),
            failAbove: String(localized: "Rest on your forearms with elbows stacked under shoulders"),
            isPrimary: true
        )
        return eval.build(successFeedback: String(localized: "Steady sphinx — lengthen through the crown."))
    }
}

// MARK: - Puppy Pose (Uttana Shishosana)

struct PuppyPoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "puppy_pose"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints) else {
            return PoseEvaluationBuilder.missingJoints(feedback: String(localized: "Kneel sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 30 - pad, max: 125 + pad,
            failAbove: String(localized: "Keep your shins grounded with hips stacked above knees")
        )
        eval.checkCondition(
            s.hip.y < s.shoulder.y - (0.05 - offPad),
            joints: [s.names.hip, s.names.shoulder],
            feedback: String(localized: "Melt your chest down while keeping your hips lifted")
        )

        let hipAngle = s.shoulder.angle(to: s.hip, p3: s.knee)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.knee,
            degrees: hipAngle, min: 35 - pad, max: 120 + pad,
            failAbove: String(localized: "Walk your hands forward to lower your heart"),
            isPrimary: true
        )
        return eval.build(successFeedback: String(localized: "Open shoulders — breathe into the stretch."))
    }
}
