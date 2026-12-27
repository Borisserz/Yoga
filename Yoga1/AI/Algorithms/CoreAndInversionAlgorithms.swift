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
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        let resolved: Side? = resolveSide(
            context: context,
            jointKeys: { [$0.wrist, $0.shoulder, $0.hip, $0.ankle] },
            extract: { names in
                guard let wr = joints[names.wrist], let sh = joints[names.shoulder],
                      let hp = joints[names.hip], let an = joints[names.ankle] else { return nil }
                return Side(names: names, wrist: wr, shoulder: sh, hip: hp, ankle: an)
            }
        )
        guard let s = resolved else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Turn sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.hip.y < s.shoulder.y - (0.04 - offPad) && s.hip.y < s.ankle.y - (0.04 - offPad),
            joints: [s.names.hip, s.names.shoulder, s.names.ankle],
            feedback: L("Lift your hips up into an inverted V")
        )

        let hipAngle = s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: hipAngle, min: 45 - pad, max: 110 + pad,
            failBelow: L("Widen your stance, the angle is too sharp"),
            failAbove: L("Lift your hips higher to sharpen the angle"),
            isPrimary: true
        )

        let armAngle = s.wrist.angle(to: s.shoulder, p3: s.hip, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.wrist, vertex: s.names.shoulder, to: s.names.hip,
            degrees: armAngle, min: 150 - pad, max: 180,
            failBelow: L("Straighten your arms and lengthen your back")
        )
        return eval.build(successFeedback: L("Perfect downward dog!"))
    }
}

// MARK: - Plank (Phalakasana)

struct PlankAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "plank"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Turn sideways so the camera sees your whole body"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        let bodyLine = s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio)
        let dx = s.ankle.x - s.shoulder.x
        let t = abs(dx) < 0.001 ? 0.5 : (s.hip.x - s.shoulder.x) / dx
        let expectedHipY = s.shoulder.y + min(max(t, 0), 1) * (s.ankle.y - s.shoulder.y)
        let hipMsg = s.hip.y > expectedHipY + 0.03
            ? L("Lift your hips — don't let them sag")
            : L("Lower your hips — keep your body in one line")

        var eval = PoseEvaluationBuilder()
        let isHorizontal = abs(s.ankle.x - s.shoulder.x) > abs(s.ankle.y - s.shoulder.y)
        let armsSupporting = s.wrist.y > s.shoulder.y + (0.06 - offPad)
        eval.checkCondition(
            isHorizontal && armsSupporting,
            joints: [s.names.shoulder, s.names.wrist, s.names.ankle],
            feedback: L("Hold a straight horizontal plank on your hands")
        )
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: bodyLine, min: 162 - pad, max: 180,
            failBelow: hipMsg, isPrimary: true
        )

        let armAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: armAngle, min: 150 - pad, max: 180,
            failBelow: L("Straighten your arms, stack shoulders over wrists")
        )
        return eval.build(successFeedback: L("Strong plank! Hold steady."))
    }
}

// MARK: - Boat (Navasana)

struct BoatAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "boat"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Sit sideways to the camera, in full view"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.ankle.y <= s.hip.y - (0.02 - offPad),
            joints: [s.names.ankle, s.names.hip],
            feedback: L("Lift your legs off the floor")
        )

        let vAngle = s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: vAngle, min: 35 - pad, max: 120 + pad,
            failBelow: L("Open the V a little and lift your chest"),
            failAbove: L("Lean back and lift into a V shape"),
            isPrimary: true
        )

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 130 - pad, max: 180,
            failBelow: L("Straighten your legs")
        )
        return eval.build(successFeedback: L("Strong core — hold the boat!"))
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
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        let resolved: Side? = resolveSide(
            context: context,
            jointKeys: { [$0.wrist, $0.elbow, $0.knee, $0.ankle] },
            extract: { names in
                guard let wr = joints[names.wrist], let el = joints[names.elbow],
                      let kn = joints[names.knee], let an = joints[names.ankle] else { return nil }
                return Side(names: names, wrist: wr, elbow: el, knee: kn, ankle: an)
            }
        )
        guard let s = resolved else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("The camera must see your full body from the side"))
        }

        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.ankle.y <= s.wrist.y - (0.05 - offPad),
            joints: [s.names.ankle, s.names.wrist],
            feedback: L("Lift your feet off the floor")
        )

        let kneeElbowDist = s.knee.distance(to: s.elbow, aspectRatio: context.aspectRatio)
        eval.checkCondition(
            kneeElbowDist <= 0.2 + offPad,
            joints: [s.names.knee, s.names.elbow],
            nearPass: kneeElbowDist <= 0.26 + offPad,
            feedback: L("Draw your knees higher toward your armpits")
        )

        let armAngle = s.wrist.angle(to: s.elbow, p3: s.knee, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.wrist, vertex: s.names.elbow, to: s.names.knee,
            degrees: armAngle, min: 0, max: 180,
            isPrimary: true
        )
        return eval.build(successFeedback: L("Great balance! You're flying!"))
    }
}

// MARK: - Bridge (Setu Bandhasana)

struct BridgeAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "bridge"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your back, sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.hip.y <= s.shoulder.y - (0.04 - offPad),
            joints: [s.names.hip, s.names.shoulder],
            feedback: L("Lift your hips toward the ceiling")
        )

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 0, max: 120 + pad,
            failAbove: L("Bend your knees, bring your heels closer")
        )

        let line = s.shoulder.angle(to: s.hip, p3: s.knee, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.knee,
            degrees: line, min: 150 - pad, max: 180,
            failBelow: L("Push your hips higher into a straight line"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Strong bridge — lift and breathe."))
    }
}

// MARK: - Camel (Ustrasana)

struct CamelAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "camel"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Kneel sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 0, max: 130 + pad,
            failAbove: L("Kneel down with hips over your knees"),
            isPrimary: true
        )
        eval.checkCondition(
            s.hip.y <= s.knee.y - (0.12 - offPad),
            joints: [s.names.hip, s.names.knee],
            feedback: L("Lift your hips and press them forward")
        )
        eval.checkCondition(
            s.shoulder.y <= s.hip.y,
            joints: [s.names.shoulder, s.names.hip],
            feedback: L("Open your chest and arch back")
        )
        eval.checkCondition(
            s.wrist.y >= s.hip.y - (0.14 + offPad),
            joints: [s.names.wrist, s.names.hip],
            feedback: L("Support your lower back or reach for your heels")
        )
        return eval.build(successFeedback: L("Deep camel — breathe into the stretch."))
    }
}

// MARK: - Cobra (Bhujangasana)

struct CobraAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "cobra"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your stomach, sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        let lift = s.hip.y - s.shoulder.y
        eval.checkCondition(
            lift >= 0.08 - offPad,
            joints: [s.names.shoulder, s.names.hip],
            nearPass: lift >= 0.04 - offPad,
            feedback: L("Lift your chest higher into the back bend")
        )
        let legsProne = s.hip.y >= s.knee.y - (0.08 + offPad)
            && abs(s.hip.y - s.ankle.y) <= 0.15 + offPad
            && abs(s.ankle.x - s.hip.x) >= 0.12 - offPad
        eval.checkCondition(
            legsProne,
            joints: [s.names.hip, s.names.knee, s.names.ankle],
            feedback: L("Keep your hips and legs on the mat")
        )

        let armAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: armAngle, min: 0, max: min(180, 176 + pad),
            failAbove: L("Soften your elbows and relax the shoulders"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Beautiful cobra — open the heart."))
    }
}

// MARK: - Sphinx (Salamba Bhujangasana)

struct SphinxAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "sphinx"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your stomach, sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(
            s.hip.y - s.shoulder.y >= 0.06 - offPad,
            joints: [s.names.shoulder, s.names.hip],
            feedback: L("Lift your chest gently off the mat")
        )
        let legsProne = s.hip.y >= s.knee.y - (0.08 + offPad)
            && abs(s.hip.y - s.ankle.y) <= 0.15 + offPad
            && abs(s.ankle.x - s.hip.x) >= 0.12 - offPad
        eval.checkCondition(
            legsProne,
            joints: [s.names.hip, s.names.knee, s.names.ankle],
            feedback: L("Keep your hips and legs resting on the mat")
        )

        let elbowAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: elbowAngle, min: 60 - pad, max: 130 + pad,
            failBelow: L("Slide your forearms slightly forward"),
            failAbove: L("Rest on your forearms with elbows stacked under shoulders"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Steady sphinx — lengthen through the crown."))
    }
}

// MARK: - Puppy Pose (Uttana Shishosana)

struct PuppyPoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "puppy_pose"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Kneel sideways to the camera"))
        }

        let pad = tolerance.anglePaddingDegrees
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 0, max: 125 + pad,
            failAbove: L("Keep your shins grounded with hips stacked above knees")
        )
        eval.checkCondition(
            s.hip.y < s.shoulder.y - (0.05 - offPad),
            joints: [s.names.hip, s.names.shoulder],
            feedback: L("Melt your chest down while keeping your hips lifted")
        )

        let hipAngle = s.shoulder.angle(to: s.hip, p3: s.knee, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.knee,
            degrees: hipAngle, min: 0, max: 120 + pad,
            failAbove: L("Walk your hands forward to lower your heart"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Open shoulders — breathe into the stretch."))
    }
}

// MARK: - Side Plank (Vasisthasana)

struct SidePlankAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "side_plank"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Turn so your full body is visible in side plank"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        let isDiagonalOrHorizontal = abs(s.ankle.x - s.shoulder.x) > abs(s.ankle.y - s.shoulder.y) * 0.75
        let supportingArm = s.wrist.y > s.shoulder.y + (0.06 - offPad)
        eval.checkCondition(
            isDiagonalOrHorizontal && supportingArm,
            joints: [s.names.shoulder, s.names.wrist, s.names.ankle],
            feedback: L("Stack your shoulder over your supporting hand")
        )
        let bodyLine = s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
            degrees: bodyLine, min: 155 - pad, max: 180,
            failBelow: L("Lift your hips into one straight diagonal line"),
            isPrimary: true
        )
        let armAngle = s.shoulder.angle(to: s.elbow, p3: s.wrist, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.shoulder, vertex: s.names.elbow, to: s.names.wrist,
            degrees: armAngle, min: 150 - pad, max: 180,
            failBelow: L("Press through your supporting arm")
        )
        return eval.build(successFeedback: L("Strong side plank — keep lifting your waist."))
    }
}

// MARK: - Bow Pose (Dhanurasana)

struct BowPoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "bow_pose"

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your belly, sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        let chestLifted = s.shoulder.y < s.hip.y - (0.06 - offPad)
        let feetLifted = s.ankle.y < s.knee.y - (0.06 - offPad)
        eval.checkCondition(
            chestLifted,
            joints: [s.names.shoulder, s.names.hip],
            feedback: L("Lift your chest gently off the mat")
        )
        eval.checkCondition(
            feetLifted,
            joints: [s.names.ankle, s.names.knee],
            feedback: L("Kick your feet up and back toward the ceiling")
        )
        let kneeAngle = s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
            degrees: kneeAngle, min: 25, max: 125 + pad,
            failAbove: L("Bend your knees and hold your ankles"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Graceful bow pose — breathe steadily."))
    }
}
