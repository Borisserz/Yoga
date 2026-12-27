import Foundation
import Vision
import CoreGraphics

// MARK: - Unsupported / Guide-only (no fake form success)

/// Fallback for poses without real joint heuristics.
/// Never reports `isCorrect` — presence tracking only, honest UX.
struct GenericPoseAlgorithm: YogaPoseAlgorithm {
    let targetPoseName: String
    var supportsLiveFormCheck: Bool { false }

    init(name: String) {
        self.targetPoseName = name
    }

    func analyzeDetailed(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
        tolerance: PoseToleranceLevel
    ) -> PoseAnalysisResult {
        if joints.isEmpty {
            return PoseEvaluationBuilder.missingJoints(feedback: L("Step into frame"))
        }
        // Never auto-succeed: live form scoring is not implemented for this pose.
        return PoseEvaluationBuilder.missingJoints(
            feedback: L("Guide mode — form scoring isn’t available for this pose yet")
        )
    }
}

// MARK: - Analyzer Factory

final class YogaPoseAnalyzer {
    private static let factories: [String: @Sendable () -> YogaPoseAlgorithm] = [
        // Standing & Balance (14)
        "tadasana": { TadasanaAlgorithm() },
        "vrksasana": { TreePoseAlgorithm() },
        "warrior_i": { WarriorIAlgorithm() },
        "warrior_ii": { VirabhadrasanaIIAlgorithm() },
        "warrior_iii": { WarriorIIIAlgorithm() },
        "triangle": { TriangleAlgorithm() },
        "utkatasana": { UtkatasanaAlgorithm() },
        "half_moon": { HalfMoonAlgorithm() },
        "eagle_pose": { EaglePoseAlgorithm() },
        "standing_forward_fold": { StandingForwardFoldAlgorithm() },
        "wide_legged_fold": { WideLeggedFoldAlgorithm() },
        "malasana": { MalasanaAlgorithm() },
        "low_lunge": { LowLungeAlgorithm() },
        "lizard_lunge": { LizardLungeAlgorithm() },

        // Core, Inversion & Backbend (11)
        "downward_dog": { DownwardDogAlgorithm() },
        "plank": { PlankAlgorithm() },
        "side_plank": { SidePlankAlgorithm() },
        "boat": { BoatAlgorithm() },
        "bakasana": { BakasanaAlgorithm() },
        "bridge": { BridgeAlgorithm() },
        "camel": { CamelAlgorithm() },
        "cobra": { CobraAlgorithm() },
        "bow_pose": { BowPoseAlgorithm() },
        "sphinx": { SphinxAlgorithm() },
        "puppy_pose": { PuppyPoseAlgorithm() },

        // Floor, Mobility & Restorative (13)
        "balasana": { BalasanaAlgorithm() },
        "seated_forward_bend": { SeatedForwardBendAlgorithm() },
        "butterfly": { ButterflyAlgorithm() },
        "corpse": { CorpsePoseAlgorithm() },
        "cat_cow": { CatCowAlgorithm() },
        "seated_twist": { SeatedTwistAlgorithm() },
        "pigeon": { PigeonAlgorithm() },
        "thread_the_needle": { ThreadTheNeedleAlgorithm() },
        "happy_baby": { HappyBabyAlgorithm() },
        "supine_twist": { SupineTwistAlgorithm() },
        "legs_up_wall": { LegsUpWallAlgorithm() },
        "neck_release": { NeckReleaseAlgorithm() },
        "seated_side_stretch": { SeatedSideStretchAlgorithm() }
    ]

    static func getAlgorithm(for poseName: String) -> YogaPoseAlgorithm {
        factories[poseName]?() ?? GenericPoseAlgorithm(name: poseName)
    }
}
