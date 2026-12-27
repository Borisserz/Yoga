import Foundation
import Vision
import CoreGraphics

// MARK: - Tadasana (Mountain Pose)

struct TadasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "tadasana"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let leftAnkle = joints[.leftAnkle], let rightAnkle = joints[.rightAnkle],
              let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 165 - pad, max: 180,
                        failBelow: L("Straighten your knees"), isPrimary: true)
        let feetDistance = abs(leftAnkle.x - rightAnkle.x)
        eval.checkCondition(feetDistance <= 0.2 + offPad, joints: [.leftAnkle, .rightAnkle],
                            nearPass: feetDistance <= 0.26 + offPad,
                            feedback: L("Bring your feet closer together"))
        eval.checkAngle(from: s.names.knee, vertex: s.names.hip, to: s.names.shoulder,
                        degrees: s.knee.angle(to: s.hip, p3: s.shoulder, aspectRatio: context.aspectRatio), min: 165 - pad, max: 180,
                        failBelow: L("Straighten your back and open your shoulders"))
        return eval.build(successFeedback: L("Great, hold mountain pose!"))
    }
}

// MARK: - Tree Pose (Vrksasana)

struct TreePoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "vrksasana"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let leftIsLifted = legs.lAnkle.y < legs.rKnee.y + offPad || legs.lAnkle.y < legs.rAnkle.y - (0.09 - offPad)
        let rightIsLifted = legs.rAnkle.y < legs.lKnee.y + offPad || legs.rAnkle.y < legs.lAnkle.y - (0.09 - offPad)
        let lifted: SideJointNames = leftIsLifted ? .left : .right
        let standing: SideJointNames = leftIsLifted ? .right : .left
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(leftIsLifted || rightIsLifted, joints: [.leftAnkle, .rightAnkle],
                            feedback: L("Lift one foot onto your inner calf or thigh"))
        eval.checkAngle(from: lifted.hip, vertex: lifted.knee, to: lifted.ankle,
                        degrees: leftIsLifted ? legs.leftKneeAngle : legs.rightKneeAngle,
                        min: 0, max: 115 + pad, failAbove: L("Bend your lifted leg more"), isPrimary: true)
        eval.checkAngle(from: standing.hip, vertex: standing.knee, to: standing.ankle,
                        degrees: leftIsLifted ? legs.rightKneeAngle : legs.leftKneeAngle,
                        min: 160 - pad, max: 180, failBelow: L("Straighten your standing leg"))
        return eval.build(successFeedback: L("Great! Hold your balance."))
    }
}

// MARK: - Warrior I (Virabhadrasana I)

struct WarriorIAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "warrior_i"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context),
              let lWrist = joints[.leftWrist], let rWrist = joints[.rightWrist],
              let lShoulder = joints[.leftShoulder], let rShoulder = joints[.rightShoulder] else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let lAngle = legs.leftKneeAngle, rAngle = legs.rightKneeAngle
        let front: SideJointNames = lAngle < rAngle ? .left : .right
        let back: SideJointNames = lAngle < rAngle ? .right : .left
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(legs.stanceWidth >= 0.16 - offPad, joints: [.leftAnkle, .rightAnkle],
                            nearPass: legs.stanceWidth >= 0.12 - offPad,
                            feedback: L("Step one foot back into a lunge"))
        eval.checkAngle(from: back.hip, vertex: back.knee, to: back.ankle,
                        degrees: max(lAngle, rAngle), min: 150 - pad, max: 180,
                        failBelow: L("Straighten your back leg"))
        eval.checkAngle(from: front.hip, vertex: front.knee, to: front.ankle,
                        degrees: min(lAngle, rAngle), min: 70 - pad, max: 130 + pad,
                        failBelow: L("Don't dip your front knee too low"),
                        failAbove: L("Bend your front knee toward 90°"), isPrimary: true)
        let overheadThreshold = 0.02 - offPad * 0.5
        eval.checkCondition(
            lWrist.y <= lShoulder.y - overheadThreshold && rWrist.y <= rShoulder.y - overheadThreshold,
            joints: [.leftWrist, .rightWrist, .leftShoulder, .rightShoulder],
            feedback: L("Reach both arms overhead")
        )
        return eval.build(successFeedback: L("Mighty Warrior I!"))
    }
}

// MARK: - Warrior II (Virabhadrasana II)

struct VirabhadrasanaIIAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "warrior_ii"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context),
              let lWrist = joints[.leftWrist], let rWrist = joints[.rightWrist] else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame, sideways"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let lAngle = legs.leftKneeAngle, rAngle = legs.rightKneeAngle
        let front: SideJointNames = lAngle < rAngle ? .left : .right
        let back: SideJointNames = lAngle < rAngle ? .right : .left
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(legs.stanceWidth >= 0.3 - offPad, joints: [.leftAnkle, .rightAnkle],
                            nearPass: legs.stanceWidth >= 0.24 - offPad,
                            feedback: L("Step your feet wider apart"))
        eval.checkAngle(from: back.hip, vertex: back.knee, to: back.ankle,
                        degrees: max(lAngle, rAngle), min: 150 - pad, max: 180,
                        failBelow: L("Straighten your back leg"))
        eval.checkAngle(from: front.hip, vertex: front.knee, to: front.ankle,
                        degrees: min(lAngle, rAngle), min: 70 - pad, max: 130 + pad,
                        failBelow: L("Your front knee angle is too sharp"),
                        failAbove: L("Bend your front knee more"), isPrimary: true)
        let armSlope = abs(lWrist.y - rWrist.y)
        let armWidth = abs(lWrist.x - rWrist.x)
        let shoulderAligned: Bool
        if let lShoulder = joints[.leftShoulder], let rShoulder = joints[.rightShoulder] {
            shoulderAligned = abs(lWrist.y - lShoulder.y) <= 0.16 + offPad
                && abs(rWrist.y - rShoulder.y) <= 0.16 + offPad
        } else {
            shoulderAligned = true
        }
        eval.checkCondition(
            armSlope <= 0.15 + offPad && armWidth >= 0.30 - offPad && shoulderAligned,
            joints: [.leftWrist, .rightWrist],
            nearPass: armSlope <= 0.22 + offPad && armWidth >= 0.22 - offPad,
            feedback: L("Keep your arms parallel to the floor")
        )
        return eval.build(successFeedback: L("Beautiful Warrior II!"))
    }
}

// MARK: - Triangle (Trikonasana)

struct TriangleAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "triangle"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context),
              let lWrist = joints[.leftWrist], let rWrist = joints[.rightWrist] else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame, facing the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let lAngle = legs.leftKneeAngle, rAngle = legs.rightKneeAngle
        let checkSide: SideJointNames = lAngle <= rAngle ? .left : .right
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(legs.stanceWidth >= 0.28 - offPad, joints: [.leftAnkle, .rightAnkle],
                            nearPass: legs.stanceWidth >= 0.22 - offPad,
                            feedback: L("Step your feet wider apart"))
        eval.checkAngle(from: checkSide.hip, vertex: checkSide.knee, to: checkSide.ankle,
                        degrees: min(lAngle, rAngle), min: 155 - pad, max: 180,
                        failBelow: L("Keep both legs straight"), isPrimary: true)
        let armSpread = abs(lWrist.y - rWrist.y)
        eval.checkCondition(armSpread >= 0.3 - offPad, joints: [.leftWrist, .rightWrist],
                            nearPass: armSpread >= 0.22 - offPad,
                            feedback: L("Open your arms in a line — one up, one down"))
        return eval.build(successFeedback: L("Lovely triangle — lengthen both sides."))
    }
}

// MARK: - Chair (Utkatasana)

struct UtkatasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "utkatasana"

    private struct Side {
        let names: SideJointNames
        let ankle, knee, hip, shoulder, wrist: CGPoint
    }

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        let resolved: Side? = resolveSide(
            context: context,
            jointKeys: { [$0.ankle, $0.knee, $0.hip, $0.shoulder, $0.wrist] },
            extract: { n in
                guard let an = joints[n.ankle], let kn = joints[n.knee],
                      let hp = joints[n.hip], let sh = joints[n.shoulder], let wr = joints[n.wrist] else { return nil }
                return Side(names: n, ankle: an, knee: kn, hip: hp, shoulder: sh, wrist: wr)
            }
        )
        guard let s = resolved else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Turn sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()

        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 70 - pad, max: 140 + pad,
                        failBelow: L("Don't squat so deep"),
                        failAbove: L("Sit lower, bend your knees"), isPrimary: true)
        eval.checkAngle(from: s.names.knee, vertex: s.names.hip, to: s.names.shoulder,
                        degrees: s.knee.angle(to: s.hip, p3: s.shoulder, aspectRatio: context.aspectRatio), min: 90 - pad, max: 180,
                        failBelow: L("Lift your chest, don't lean too far forward"))
        eval.checkCondition(s.wrist.y <= s.shoulder.y + offPad * 0.5, joints: [s.names.wrist, s.names.shoulder],
                            feedback: L("Raise your arms overhead"))
        return eval.build(successFeedback: L("Powerful pose! Hold it!"))
    }
}

// MARK: - Half Moon (Ardha Chandrasana)

struct HalfMoonAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "half_moon"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let leftLifted = legs.lAnkle.y < legs.rAnkle.y - (0.15 - offPad)
        let rightLifted = legs.rAnkle.y < legs.lAnkle.y - (0.15 - offPad)
        let standing: SideJointNames = leftLifted ? .right : .left
        let lifted: SideJointNames = leftLifted ? .left : .right
        var eval = PoseEvaluationBuilder()

        eval.checkCondition(leftLifted || rightLifted, joints: [.leftAnkle, .rightAnkle],
                            feedback: L("Lift one leg up, parallel to the floor"))
        eval.checkAngle(from: standing.hip, vertex: standing.knee, to: standing.ankle,
                        degrees: leftLifted ? legs.rightKneeAngle : legs.leftKneeAngle,
                        min: 160 - pad, max: 180, failBelow: L("Straighten your standing leg"), isPrimary: true)
        eval.checkAngle(from: lifted.hip, vertex: lifted.knee, to: lifted.ankle,
                        degrees: leftLifted ? legs.leftKneeAngle : legs.rightKneeAngle,
                        min: 150 - pad, max: 180, failBelow: L("Extend your lifted leg straight"))
        return eval.build(successFeedback: L("Floating half moon — find your balance!"))
    }
}

// MARK: - Standing Forward Fold & Malasana

struct StandingForwardFoldAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "standing_forward_fold"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Turn sideways so the camera sees your full body"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(s.hip.y < s.ankle.y - (0.15 - offPad),
                            joints: [s.names.hip, s.names.ankle],
                            feedback: L("Stand tall before folding forward from your hips"))
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 145 - pad, max: 180,
                        failBelow: L("Keep your legs mostly straight with a soft micro-bend"))
        eval.checkAngle(from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 85 + pad,
                        failAbove: L("Hinge forward from your hips and fold deeper"), isPrimary: true)
        return eval.build(successFeedback: L("Deep fold — release your neck and shoulders."))
    }
}

struct MalasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "malasana"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 105 + pad,
                        failAbove: L("Sink your hips lower into a deep squat"), isPrimary: true)
        eval.checkCondition(s.shoulder.y < s.hip.y - (0.06 - offPad), joints: [s.names.shoulder, s.names.hip],
                            feedback: L("Lift your chest tall and lengthen your spine"))
        return eval.build(successFeedback: L("Grounded squat — breathe into your hips."))
    }
}

// MARK: - Low Lunge & Lizard Lunge

private struct LungeSides {
    let frontNames: SideJointNames
    let frontHip, frontKnee, frontAnkle, shoulder: CGPoint
    let shoulderName: VNHumanBodyPoseObservation.JointName
    let stanceWidth: CGFloat
}

private func resolveLunge(_ joints: PoseJointMap, context: PoseAnalysisContext) -> LungeSides? {
    guard let legs = resolveTwoLegs(joints, context: context) else { return nil }
    let leftIsFront = legs.leftKneeAngle <= legs.rightKneeAngle
    let frontNames: SideJointNames = leftIsFront ? .left : .right
    let backNames: SideJointNames = leftIsFront ? .right : .left
    let sameShoulder = joints[frontNames.shoulder]
    guard let shoulder = sameShoulder ?? joints[backNames.shoulder] else { return nil }
    let shoulderName = sameShoulder != nil ? frontNames.shoulder : backNames.shoulder
    return LungeSides(
        frontNames: frontNames,
        frontHip: leftIsFront ? legs.lHip : legs.rHip,
        frontKnee: leftIsFront ? legs.lKnee : legs.rKnee,
        frontAnkle: leftIsFront ? legs.lAnkle : legs.rAnkle,
        shoulder: shoulder, shoulderName: shoulderName, stanceWidth: legs.stanceWidth
    )
}

struct LowLungeAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "low_lunge"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let lunge = resolveLunge(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step sideways into full view"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(lunge.stanceWidth >= 0.18 - offPad, joints: [.leftAnkle, .rightAnkle],
                            feedback: L("Step your back leg further behind you"))
        eval.checkAngle(from: lunge.frontNames.hip, vertex: lunge.frontNames.knee, to: lunge.frontNames.ankle,
                        degrees: lunge.frontHip.angle(to: lunge.frontKnee, p3: lunge.frontAnkle, aspectRatio: context.aspectRatio),
                        min: 70 - pad, max: 125 + pad,
                        failBelow: L("Ease your front knee slightly back"),
                        failAbove: L("Bend your front knee deeper"), isPrimary: true)
        eval.checkCondition(abs(lunge.frontHip.y - lunge.frontKnee.y) <= 0.22 + offPad,
                            joints: [lunge.frontNames.hip, lunge.frontNames.knee],
                            feedback: L("Sink your hips deeper toward your front knee"))
        eval.checkCondition(lunge.shoulder.y < lunge.frontHip.y - (0.08 - offPad),
                            joints: [lunge.shoulderName, lunge.frontNames.hip],
                            feedback: L("Lift your torso upright above your hips"))
        return eval.build(successFeedback: L("Open hips — lift gently through the chest."))
    }
}

struct LizardLungeAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "lizard_lunge"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let lunge = resolveLunge(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step sideways into full view"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(lunge.stanceWidth >= 0.20 - offPad, joints: [.leftAnkle, .rightAnkle],
                            feedback: L("Slide your back leg further behind you"))
        eval.checkAngle(from: lunge.frontNames.hip, vertex: lunge.frontNames.knee, to: lunge.frontNames.ankle,
                        degrees: lunge.frontHip.angle(to: lunge.frontKnee, p3: lunge.frontAnkle, aspectRatio: context.aspectRatio),
                        min: 55 - pad, max: 120 + pad,
                        failBelow: L("Shift slightly back over your front heel"),
                        failAbove: L("Bend deeply into your front knee"), isPrimary: true)
        eval.checkAngle(from: lunge.shoulderName, vertex: lunge.frontNames.hip, to: lunge.frontNames.knee,
                        degrees: lunge.shoulder.angle(to: lunge.frontHip, p3: lunge.frontKnee, aspectRatio: context.aspectRatio),
                        min: 0, max: 75 + pad,
                        failAbove: L("Lower your chest closer to the mat inside your front leg"))
        return eval.build(successFeedback: L("Deep lizard lunge — soften into the stretch."))
    }
}

// MARK: - Warrior III (Virabhadrasana III)

struct WarriorIIIAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "warrior_iii"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context),
              let shoulder = joints[.leftShoulder] ?? joints[.rightShoulder] else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step sideways into full view"))
        }
        let shoulderName: VNHumanBodyPoseObservation.JointName = joints[.leftShoulder] != nil ? .leftShoulder : .rightShoulder
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let leftIsLifted = legs.lAnkle.y < legs.rAnkle.y
        let liftedNames: SideJointNames = leftIsLifted ? .left : .right
        let standingNames: SideJointNames = leftIsLifted ? .right : .left
        let liftedAnkle = leftIsLifted ? legs.lAnkle : legs.rAnkle
        let liftedHip = leftIsLifted ? legs.lHip : legs.rHip
        let standingAnkle = leftIsLifted ? legs.rAnkle : legs.lAnkle
        let standingKneeAngle = leftIsLifted ? legs.rightKneeAngle : legs.leftKneeAngle

        var eval = PoseEvaluationBuilder()
        eval.checkCondition(
            standingAnkle.y - liftedAnkle.y >= 0.14 - offPad,
            joints: [.leftAnkle, .rightAnkle],
            feedback: L("Lift your back leg higher behind you")
        )
        eval.checkAngle(
            from: standingNames.hip, vertex: standingNames.knee, to: standingNames.ankle,
            degrees: standingKneeAngle, min: 155 - pad, max: 180,
            failBelow: L("Keep your standing leg strong and straight")
        )
        let torsoLegLine = shoulder.angle(to: liftedHip, p3: liftedAnkle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: shoulderName, vertex: liftedNames.hip, to: liftedNames.ankle,
            degrees: torsoLegLine, min: 140 - pad, max: 180,
            failBelow: L("Align your torso and raised leg in one horizontal line"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Balanced Warrior III — reach long."))
    }
}

// MARK: - Wide-Legged Fold (Prasarita Padottanasana)

struct WideLeggedFoldAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "wide_legged_fold"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context),
              let shoulder = joints[.leftShoulder] ?? joints[.rightShoulder] else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let shoulderName: VNHumanBodyPoseObservation.JointName = joints[.leftShoulder] != nil ? .leftShoulder : .rightShoulder
        let useLeft = joints[.leftShoulder] != nil
        let refHip = useLeft ? legs.lHip : legs.rHip
        let refAnkle = useLeft ? legs.lAnkle : legs.rAnkle
        let refHipName: VNHumanBodyPoseObservation.JointName = useLeft ? .leftHip : .rightHip
        let refAnkleName: VNHumanBodyPoseObservation.JointName = useLeft ? .leftAnkle : .rightAnkle

        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(
            legs.stanceWidth >= 0.24 - offPad,
            joints: [.leftAnkle, .rightAnkle],
            nearPass: legs.stanceWidth >= 0.18 - offPad,
            feedback: L("Step your feet wide apart")
        )
        let minKnee = min(legs.leftKneeAngle, legs.rightKneeAngle)
        eval.checkAngle(
            from: .leftHip, vertex: .leftKnee, to: .leftAnkle,
            degrees: minKnee, min: 155 - pad, max: 180,
            failBelow: L("Keep both legs straight and engaged")
        )
        let foldAngle = shoulder.angle(to: refHip, p3: refAnkle, aspectRatio: context.aspectRatio)
        eval.checkAngle(
            from: shoulderName, vertex: refHipName, to: refAnkleName,
            degrees: foldAngle, min: 0, max: 100 + pad,
            failAbove: L("Fold forward from your hips and relax your neck"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Deep wide-legged fold — breathe into your hamstrings."))
    }
}

// MARK: - Eagle Pose (Garudasana)

struct EaglePoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "eagle_pose"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let legs = resolveTwoLegs(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step fully into the frame"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        let leftBentMore = legs.leftKneeAngle < legs.rightKneeAngle
        let standingAngle = leftBentMore ? legs.rightKneeAngle : legs.leftKneeAngle
        let standingNames: SideJointNames = leftBentMore ? .right : .left
        let crossedLeg = abs(legs.lKnee.x - legs.rKnee.x) <= 0.14 + offPad
        let liftedAnkle = abs(legs.lAnkle.y - legs.rAnkle.y) >= 0.04 - offPad * 0.5

        var eval = PoseEvaluationBuilder()
        eval.checkCondition(
            crossedLeg || liftedAnkle,
            joints: [.leftKnee, .rightKnee, .leftAnkle, .rightAnkle],
            feedback: L("Wrap one thigh gently over the other")
        )
        if let lWrist = joints[.leftWrist], let rWrist = joints[.rightWrist] {
            let handsTogether = abs(lWrist.x - rWrist.x) <= 0.18 + offPad
            eval.checkCondition(
                handsTogether,
                joints: [.leftWrist, .rightWrist],
                feedback: L("Bring your forearms and palms together in front of your chest")
            )
        }
        eval.checkAngle(
            from: standingNames.hip, vertex: standingNames.knee, to: standingNames.ankle,
            degrees: standingAngle, min: 85 - pad, max: 160 + pad,
            failBelow: L("Ease slightly up from your squat"),
            failAbove: L("Bend your standing knee deeper"),
            isPrimary: true
        )
        return eval.build(successFeedback: L("Focused Eagle pose — keep your gaze steady."))
    }
}
