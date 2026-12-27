import Foundation
import Vision
import CoreGraphics

private func firstJoint(
    _ joints: PoseJointMap,
    _ primary: VNHumanBodyPoseObservation.JointName,
    _ fallback: VNHumanBodyPoseObservation.JointName
) -> (name: VNHumanBodyPoseObservation.JointName, point: CGPoint)? {
    if let p = joints[primary] { return (primary, p) }
    if let p = joints[fallback] { return (fallback, p) }
    return nil
}

// MARK: - Child's Pose (Balasana)

struct BalasanaAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "balasana"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let hip = firstJoint(joints, .leftHip, .rightHip),
              let shoulder = firstJoint(joints, .leftShoulder, .rightShoulder),
              let ankle = firstJoint(joints, .leftAnkle, .rightAnkle) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie down on the mat, sideways to the camera"))
        }
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        let hipAnkleDist = hip.point.distance(to: ankle.point, aspectRatio: context.aspectRatio)
        eval.checkCondition(hipAnkleDist <= 0.2 + offPad, joints: [hip.name, ankle.name],
                            nearPass: hipAnkleDist <= 0.26 + offPad,
                            feedback: L("Lower your hips onto your heels"))
        eval.checkCondition(shoulder.point.y >= hip.point.y - (0.12 + offPad), joints: [shoulder.name, hip.name],
                            feedback: L("Bring your chest and forehead to the mat"))
        eval.checkAngle(from: shoulder.name, vertex: hip.name, to: ankle.name,
                        degrees: shoulder.point.angle(to: hip.point, p3: ankle.point, aspectRatio: context.aspectRatio), min: 0, max: 180, isPrimary: true)
        return eval.build(successFeedback: L("Breathe deeply. You are calm."))
    }
}

// MARK: - Seated Forward Bend (Paschimottanasana)

struct SeatedForwardBendAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "seated_forward_bend"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Sit sideways to the camera, legs in view"))
        }
        let pad = tolerance.anglePaddingDegrees
        var eval = PoseEvaluationBuilder()
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 150 - pad, max: 180,
                        failBelow: L("Straighten your legs in front of you"))
        eval.checkAngle(from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 75 + pad,
                        failAbove: L("Hinge at the hips and fold forward"), isPrimary: true)
        return eval.build(successFeedback: L("Lovely fold — relax your neck."))
    }
}

// MARK: - Corpse Pose (Savasana)

struct CorpsePoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "corpse"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie flat on your back, sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        let ys = [s.wrist.y, s.shoulder.y, s.hip.y, s.ankle.y]
        let ySpan = (ys.max() ?? 0) - (ys.min() ?? 0)
        eval.checkCondition(ySpan <= 0.16 + offPad,
                            joints: [s.names.wrist, s.names.shoulder, s.names.hip, s.names.ankle],
                            nearPass: ySpan <= 0.22 + offPad,
                            feedback: L("Lie flat along the mat so your body is level"))
        eval.checkAngle(from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio), min: 155 - pad, max: 180,
                        failBelow: L("Relax and extend your legs flat on the mat"), isPrimary: true)
        return eval.build(successFeedback: L("Completely relaxed — rest in Savasana."))
    }
}

// MARK: - Cat-Cow (Marjaryasana-Bitilasana)

struct CatCowAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "cat_cow"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestSide(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Come onto hands and knees, sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 130 + pad,
                        failAbove: L("Stack your hips over your knees"))
        eval.checkCondition(s.wrist.y > s.shoulder.y + (0.08 - offPad), joints: [s.names.wrist, s.names.shoulder],
                            feedback: L("Plant your hands directly below your shoulders"))
        eval.checkAngle(from: s.names.shoulder, vertex: s.names.hip, to: s.names.knee,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.knee, aspectRatio: context.aspectRatio), min: 60 - pad, max: 145 + pad,
                        failBelow: L("Keep your spine long as you flow between Cat and Cow"), isPrimary: true)
        return eval.build(successFeedback: L("Smooth breath — move gently through your spine."))
    }
}

// MARK: - Seated Twist (Ardha Matsyendrasana)

struct SeatedTwistAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "seated_twist"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let lSh = joints[.leftShoulder], let rSh = joints[.rightShoulder],
              let leg = bestBentLeg(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Sit tall in full view of the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        let avgShoulderY = (lSh.y + rSh.y) / 2
        eval.checkCondition(avgShoulderY < leg.hip.y - (0.12 - offPad),
                            joints: [.leftShoulder, .rightShoulder, leg.names.hip],
                            feedback: L("Sit tall and lengthen your spine upward"))
        let shoulderSpan = lSh.distance(to: rSh, aspectRatio: context.aspectRatio)
        eval.checkCondition(shoulderSpan >= 0.05 - offPad * 0.5, joints: [.leftShoulder, .rightShoulder],
                            feedback: L("Open your chest and shoulders into the twist"))
        eval.checkAngle(from: leg.names.hip, vertex: leg.names.knee, to: leg.names.ankle,
                        degrees: leg.hip.angle(to: leg.knee, p3: leg.ankle, aspectRatio: context.aspectRatio), min: 0, max: 135 + pad,
                        failAbove: L("Bend your knee to anchor your seat"), isPrimary: true)
        return eval.build(successFeedback: L("Tall spine — twist gently from your core."))
    }
}

// MARK: - Pigeon (Eka Pada Rajakapotasana)

struct PigeonAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "pigeon"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestBentLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Come into Pigeon pose sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 115 + pad,
                        failAbove: L("Bend your front knee comfortably under your hips"), isPrimary: true)
        eval.checkCondition(abs(s.hip.y - s.knee.y) <= 0.18 + offPad, joints: [s.names.hip, s.names.knee],
                            feedback: L("Settle your hips down toward the mat"))
        eval.checkCondition(s.shoulder.y < s.hip.y - (0.08 - offPad), joints: [s.shoulderName, s.names.hip],
                            feedback: L("Lift your chest tall over your pelvis"))
        return eval.build(successFeedback: L("Soften your hips — breathe steadily."))
    }
}

// MARK: - Thread the Needle (Parsva Balasana)

struct ThreadTheNeedleAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "thread_the_needle"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        let sideFor: (SideJointNames) -> SideLegTorsoPoints? = { n in
            guard let sh = joints[n.shoulder], let hp = joints[n.hip],
                  let kn = joints[n.knee], let an = joints[n.ankle] else { return nil }
            return SideLegTorsoPoints(names: n, shoulderName: n.shoulder, shoulder: sh, hip: hp, knee: kn, ankle: an)
        }
        let chosen: SideLegTorsoPoints?
        if let left = sideFor(.left), let right = sideFor(.right) {
            chosen = right.shoulder.y > left.shoulder.y ? right : left
        } else {
            chosen = sideFor(.left) ?? sideFor(.right)
        }
        guard let s = chosen else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Kneel sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 130 + pad,
                        failAbove: L("Keep your hips stacked above your knees"))
        eval.checkCondition(s.hip.y < s.shoulder.y - (0.05 - offPad), joints: [s.names.hip, s.names.shoulder],
                            feedback: L("Lower your shoulder toward the mat with hips lifted"))
        eval.checkAngle(from: s.names.shoulder, vertex: s.names.hip, to: s.names.knee,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.knee, aspectRatio: context.aspectRatio), min: 0, max: 125 + pad,
                        failAbove: L("Reach your arm underneath toward the floor"), isPrimary: true)
        return eval.build(successFeedback: L("Relax your shoulder — gentle upper-back release."))
    }
}

// MARK: - Happy Baby (Ananda Balasana)

struct HappyBabyAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "happy_baby"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your back, sideways to the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(abs(s.shoulder.y - s.hip.y) <= 0.16 + offPad, joints: [s.names.shoulder, s.names.hip],
                            feedback: L("Keep your back and shoulders resting on the mat"))
        eval.checkCondition(s.knee.y < s.hip.y - (0.03 - offPad) && s.ankle.y < s.hip.y - (0.05 - offPad),
                            joints: [s.names.knee, s.names.ankle, s.names.hip],
                            feedback: L("Draw your knees up toward your armpits"))
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 120 + pad,
                        failAbove: L("Bend your knees deeply with shins vertical"), isPrimary: true)
        return eval.build(successFeedback: L("Playful and grounded — gently rock side to side."))
    }
}

// MARK: - Supine Twist & Legs Up the Wall

struct SupineTwistAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "supine_twist"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestBentLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your back in full view of the camera"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(abs(s.shoulder.y - s.hip.y) <= 0.18 + offPad, joints: [s.shoulderName, s.names.hip],
                            feedback: L("Keep your shoulders relaxed into the mat"))
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 0, max: 135 + pad,
                        failAbove: L("Bend your knees comfortably"), isPrimary: true)
        eval.checkAngle(from: s.shoulderName, vertex: s.names.hip, to: s.names.knee,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.knee, aspectRatio: context.aspectRatio), min: 0, max: 145 + pad,
                        failAbove: L("Draw your bent knees gently across your hips"))
        return eval.build(successFeedback: L("Gentle spinal release — soften both shoulders."))
    }
}

struct LegsUpWallAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "legs_up_wall"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let s = bestLegTorso(joints, context: context) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Lie on your back sideways with legs up"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(s.ankle.y < s.hip.y - (0.15 - offPad), joints: [s.names.ankle, s.names.hip],
                            feedback: L("Extend your legs straight up the wall"))
        eval.checkAngle(from: s.names.hip, vertex: s.names.knee, to: s.names.ankle,
                        degrees: s.hip.angle(to: s.knee, p3: s.ankle, aspectRatio: context.aspectRatio), min: 145 - pad, max: 180,
                        failBelow: L("Relax and lengthen your legs upward"))
        eval.checkAngle(from: s.names.shoulder, vertex: s.names.hip, to: s.names.ankle,
                        degrees: s.shoulder.angle(to: s.hip, p3: s.ankle, aspectRatio: context.aspectRatio), min: 65 - pad, max: 115 + pad,
                        failBelow: L("Ease your hips back slightly into an L shape"),
                        failAbove: L("Bring your hips closer so your body forms an L shape"), isPrimary: true)
        return eval.build(successFeedback: L("Restorative L-shape — let your legs feel weightless."))
    }
}

// MARK: - Neck Release & Seated Side Stretch

struct NeckReleaseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "neck_release"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let lSh = joints[.leftShoulder], let rSh = joints[.rightShoulder], let nose = joints[.nose] else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Face the camera with shoulders and head in frame"))
        }
        let offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        let midX = (lSh.x + rSh.x) / 2, midY = (lSh.y + rSh.y) / 2
        eval.checkCondition(nose.y < midY - 0.04, joints: [.nose, .leftShoulder, .rightShoulder],
                            feedback: L("Sit upright with your head above your shoulders"))
        eval.checkCondition(abs(lSh.y - rSh.y) <= 0.08 + offPad, joints: [.leftShoulder, .rightShoulder],
                            feedback: L("Keep both shoulders level and relaxed"))
        eval.checkCondition(abs(nose.x - midX) >= max(0.005, 0.015 - offPad * 0.3), joints: [.nose],
                            feedback: L("Gently tilt your ear toward one shoulder"))
        eval.checkAngle(from: .leftShoulder, vertex: .nose, to: .rightShoulder,
                        degrees: lSh.angle(to: nose, p3: rSh, aspectRatio: context.aspectRatio), min: 0, max: 180, isPrimary: true)
        return eval.build(successFeedback: L("Soft neck release — breathe into the side of your neck."))
    }
}

struct SeatedSideStretchAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "seated_side_stretch"

    private struct Side {
        let names: SideJointNames
        let shoulder, hip, wrist: CGPoint
    }

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        let extract: (SideJointNames) -> Side? = { n in
            guard let sh = joints[n.shoulder], let hp = joints[n.hip], let wr = joints[n.wrist] else { return nil }
            return Side(names: n, shoulder: sh, hip: hp, wrist: wr)
        }
        let chosen: Side?
        if let left = extract(.left), let right = extract(.right) {
            chosen = right.wrist.y < left.wrist.y ? right : left
        } else {
            chosen = resolveSide(context: context, jointKeys: { [$0.shoulder, $0.hip, $0.wrist] }, extract: extract)
        }
        guard let active = chosen else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Sit in full view with your arms visible"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(active.shoulder.y < active.hip.y - (0.12 - offPad),
                            joints: [active.names.shoulder, active.names.hip],
                            feedback: L("Sit tall through your spine"))
        eval.checkCondition(active.wrist.y < active.shoulder.y - (0.05 - offPad),
                            joints: [active.names.wrist, active.names.shoulder],
                            feedback: L("Reach one arm overhead into a side bend"))
        eval.checkAngle(from: active.names.hip, vertex: active.names.shoulder, to: active.names.wrist,
                        degrees: active.hip.angle(to: active.shoulder, p3: active.wrist, aspectRatio: context.aspectRatio), min: 100 - pad, max: 180,
                        failBelow: L("Lengthen your raised arm overhead"), isPrimary: true)
        return eval.build(successFeedback: L("Long side stretch — breathe into your ribs."))
    }
}

// MARK: - Butterfly (Baddha Konasana)

struct ButterflyAlgorithm: YogaPoseAlgorithm {
    let targetPoseName = "butterfly"

    func analyzeDetailed(
        joints: PoseJointMap,
        tolerance: PoseToleranceLevel,
        context: PoseAnalysisContext
    ) -> PoseAnalysisResult {
        guard let leg = bestBentLeg(joints, context: context),
              let shoulder = firstJoint(joints, .leftShoulder, .rightShoulder) else {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Sit tall facing the camera with legs in view"))
        }
        let pad = tolerance.anglePaddingDegrees, offPad = tolerance.offsetPadding
        var eval = PoseEvaluationBuilder()
        eval.checkCondition(shoulder.point.y < leg.hip.y - (0.12 - offPad),
                            joints: [shoulder.name, leg.names.hip],
                            feedback: L("Sit tall and lengthen your spine upward"))
        eval.checkCondition(leg.ankle.y >= leg.hip.y - (0.08 + offPad),
                            joints: [leg.names.ankle, leg.names.hip],
                            feedback: L("Bring the soles of your feet together on the mat"))
        eval.checkAngle(from: leg.names.hip, vertex: leg.names.knee, to: leg.names.ankle,
                        degrees: leg.hip.angle(to: leg.knee, p3: leg.ankle, aspectRatio: context.aspectRatio),
                        min: 0, max: 115 + pad,
                        failAbove: L("Bend your knees and draw your heels closer"), isPrimary: true)
        return eval.build(successFeedback: L("Open hips — breathe softly in Butterfly pose."))
    }
}
