import XCTest
import Vision
import CoreGraphics
@testable import Yoga1

final class PoseAlgorithmTests: XCTestCase {

    typealias Joints = [VNHumanBodyPoseObservation.JointName: CGPoint]

    // NOTE: CameraManager normalizes coordinates so y = 0 is the top and y = 1
    // is the bottom of the frame.

    @MainActor
    func testTadasanaCorrectWhenStandingStraight() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.50, y: 0.20),
            .leftHip:      CGPoint(x: 0.50, y: 0.50),
            .leftKnee:     CGPoint(x: 0.50, y: 0.75),
            .leftAnkle:    CGPoint(x: 0.50, y: 0.95),
            .rightAnkle:   CGPoint(x: 0.52, y: 0.95)
        ]
        let (isCorrect, _) = TadasanaAlgorithm().analyze(joints: joints)
        XCTAssertTrue(isCorrect)
    }

    @MainActor
    func testTadasanaFailsWhenKneesBent() {
        // Knee pushed forward so the hip-knee-ankle angle is far from straight.
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.50, y: 0.20),
            .leftHip:      CGPoint(x: 0.50, y: 0.50),
            .leftKnee:     CGPoint(x: 0.70, y: 0.70),
            .leftAnkle:    CGPoint(x: 0.50, y: 0.95),
            .rightAnkle:   CGPoint(x: 0.52, y: 0.95)
        ]
        let (isCorrect, _) = TadasanaAlgorithm().analyze(joints: joints)
        XCTAssertFalse(isCorrect)
    }

    @MainActor
    func testAlgorithmReportsMissingJoints() {
        let (isCorrect, feedback) = TadasanaAlgorithm().analyze(joints: [:])
        XCTAssertFalse(isCorrect)
        XCTAssertFalse(feedback.isEmpty)
    }

    @MainActor
    func testFactoryReturnsAlgorithmForKnownKey() {
        // Known keys must not fall through to the generic algorithm.
        let algo = YogaPoseAnalyzer.getAlgorithm(for: "tadasana")
        XCTAssertTrue(algo is TadasanaAlgorithm)
    }

    @MainActor
    func testFactoryFallsBackForUnknownKey() {
        let algo = YogaPoseAnalyzer.getAlgorithm(for: "does_not_exist")
        XCTAssertTrue(algo is GenericPoseAlgorithm)
    }

    // MARK: - New pose algorithms

    @MainActor
    func testFactoryWiresUpNewAlgorithms() {
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "plank") is PlankAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "cobra") is CobraAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "triangle") is TriangleAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "boat") is BoatAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "warrior_i") is WarriorIAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "half_moon") is HalfMoonAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "camel") is CamelAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "bridge") is BridgeAlgorithm)
        XCTAssertTrue(YogaPoseAnalyzer.getAlgorithm(for: "seated_forward_bend") is SeatedForwardBendAlgorithm)
    }

    @MainActor
    func testPlankCorrectWhenBodyIsOneLine() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.20, y: 0.50),
            .leftElbow:    CGPoint(x: 0.20, y: 0.70),
            .leftWrist:    CGPoint(x: 0.20, y: 0.90),
            .leftHip:      CGPoint(x: 0.50, y: 0.55),
            .leftKnee:     CGPoint(x: 0.68, y: 0.58),
            .leftAnkle:    CGPoint(x: 0.85, y: 0.60)
        ]
        XCTAssertTrue(PlankAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testPlankFailsWhenHipsSag() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.20, y: 0.40),
            .leftElbow:    CGPoint(x: 0.20, y: 0.60),
            .leftWrist:    CGPoint(x: 0.20, y: 0.80),
            .leftHip:      CGPoint(x: 0.50, y: 0.70),
            .leftKnee:     CGPoint(x: 0.68, y: 0.55),
            .leftAnkle:    CGPoint(x: 0.85, y: 0.40)
        ]
        XCTAssertFalse(PlankAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testBoatCorrectWhenFeetLiftedInV() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.35, y: 0.45),
            .leftElbow:    CGPoint(x: 0.40, y: 0.50),
            .leftWrist:    CGPoint(x: 0.45, y: 0.55),
            .leftHip:      CGPoint(x: 0.50, y: 0.70),
            .leftKnee:     CGPoint(x: 0.70, y: 0.55),
            .leftAnkle:    CGPoint(x: 0.85, y: 0.40)
        ]
        XCTAssertTrue(BoatAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testBoatFailsWhenFeetOnFloor() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.35, y: 0.45),
            .leftElbow:    CGPoint(x: 0.40, y: 0.55),
            .leftWrist:    CGPoint(x: 0.45, y: 0.60),
            .leftHip:      CGPoint(x: 0.50, y: 0.70),
            .leftKnee:     CGPoint(x: 0.65, y: 0.85),
            .leftAnkle:    CGPoint(x: 0.80, y: 0.95)
        ]
        XCTAssertFalse(BoatAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testTriangleCorrectWithWideStanceAndOpenArms() {
        let joints: Joints = [
            .leftHip:     CGPoint(x: 0.30, y: 0.50),
            .leftKnee:    CGPoint(x: 0.25, y: 0.72),
            .leftAnkle:   CGPoint(x: 0.20, y: 0.95),
            .rightHip:    CGPoint(x: 0.60, y: 0.50),
            .rightKnee:   CGPoint(x: 0.70, y: 0.72),
            .rightAnkle:  CGPoint(x: 0.80, y: 0.95),
            .leftWrist:   CGPoint(x: 0.15, y: 0.20),
            .rightWrist:  CGPoint(x: 0.85, y: 0.85)
        ]
        XCTAssertTrue(TriangleAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testCobraCorrectWhenChestLiftedHipsDown() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.30, y: 0.55),
            .leftElbow:    CGPoint(x: 0.35, y: 0.70),
            .leftWrist:    CGPoint(x: 0.40, y: 0.80),
            .leftHip:      CGPoint(x: 0.60, y: 0.75),
            .leftKnee:     CGPoint(x: 0.80, y: 0.78),
            .leftAnkle:    CGPoint(x: 0.95, y: 0.80)
        ]
        XCTAssertTrue(CobraAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testDownwardDogWorksFromRightSide() {
        let joints: Joints = [
            .rightWrist: CGPoint(x: 0.20, y: 0.85),
            .rightShoulder: CGPoint(x: 0.35, y: 0.65),
            .rightHip: CGPoint(x: 0.55, y: 0.35),
            .rightAnkle: CGPoint(x: 0.80, y: 0.85)
        ]
        XCTAssertTrue(DownwardDogAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testTadasanaWorksFromRightSide() {
        let joints: Joints = [
            .rightShoulder: CGPoint(x: 0.50, y: 0.20),
            .rightHip: CGPoint(x: 0.50, y: 0.50),
            .rightKnee: CGPoint(x: 0.50, y: 0.75),
            .rightAnkle: CGPoint(x: 0.50, y: 0.95),
            .leftAnkle: CGPoint(x: 0.52, y: 0.95)
        ]
        XCTAssertTrue(TadasanaAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testUtkatasanaWorksFromRightSide() {
        let joints: Joints = [
            .rightWrist: CGPoint(x: 0.65, y: 0.15),
            .rightShoulder: CGPoint(x: 0.55, y: 0.35),
            .rightHip: CGPoint(x: 0.42, y: 0.60),
            .rightKnee: CGPoint(x: 0.62, y: 0.72),
            .rightAnkle: CGPoint(x: 0.58, y: 0.95)
        ]
        XCTAssertTrue(UtkatasanaAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testBakasanaWorksFromRightSide() {
        let joints: Joints = [
            .rightWrist: CGPoint(x: 0.40, y: 0.85),
            .rightElbow: CGPoint(x: 0.42, y: 0.68),
            .rightKnee: CGPoint(x: 0.48, y: 0.65),
            .rightAnkle: CGPoint(x: 0.68, y: 0.68)
        ]
        XCTAssertTrue(BakasanaAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testTreePoseAcceptsBeginnerCalfPlacement() {
        let joints: Joints = [
            .leftHip: CGPoint(x: 0.45, y: 0.48),
            .leftKnee: CGPoint(x: 0.45, y: 0.72),
            .leftAnkle: CGPoint(x: 0.45, y: 0.94),
            .rightHip: CGPoint(x: 0.55, y: 0.48),
            .rightKnee: CGPoint(x: 0.68, y: 0.66),
            .rightAnkle: CGPoint(x: 0.48, y: 0.79)
        ]
        XCTAssertTrue(TreePoseAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testWarriorIRejectsNarrowStance() {
        let joints: Joints = [
            .leftHip: CGPoint(x: 0.46, y: 0.50),
            .leftKnee: CGPoint(x: 0.58, y: 0.70),
            .leftAnkle: CGPoint(x: 0.48, y: 0.95),
            .rightHip: CGPoint(x: 0.54, y: 0.50),
            .rightKnee: CGPoint(x: 0.54, y: 0.72),
            .rightAnkle: CGPoint(x: 0.54, y: 0.95),
            .leftShoulder: CGPoint(x: 0.46, y: 0.25),
            .rightShoulder: CGPoint(x: 0.54, y: 0.25),
            .leftWrist: CGPoint(x: 0.46, y: 0.08),
            .rightWrist: CGPoint(x: 0.54, y: 0.08)
        ]
        XCTAssertFalse(WarriorIAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testDownwardDogRejectsLowHips() {
        let joints: Joints = [
            .leftWrist: CGPoint(x: 0.20, y: 0.85),
            .leftShoulder: CGPoint(x: 0.35, y: 0.55),
            .leftHip: CGPoint(x: 0.60, y: 0.70),
            .leftAnkle: CGPoint(x: 0.85, y: 0.85)
        ]
        XCTAssertFalse(DownwardDogAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testCamelRejectsUprightKneelingWithRaisedArms() {
        let joints: Joints = [
            .leftWrist: CGPoint(x: 0.48, y: 0.12),
            .leftElbow: CGPoint(x: 0.48, y: 0.22),
            .leftShoulder: CGPoint(x: 0.48, y: 0.34),
            .leftHip: CGPoint(x: 0.50, y: 0.58),
            .leftKnee: CGPoint(x: 0.50, y: 0.84),
            .leftAnkle: CGPoint(x: 0.68, y: 0.88)
        ]
        XCTAssertFalse(CamelAlgorithm().analyze(joints: joints).isCorrect)
    }

    @MainActor
    func testStandingForwardFoldRejectsSupinePosition() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.25, y: 0.82),
            .leftHip: CGPoint(x: 0.55, y: 0.82),
            .leftKnee: CGPoint(x: 0.72, y: 0.82),
            .leftAnkle: CGPoint(x: 0.90, y: 0.82)
        ]
        XCTAssertFalse(StandingForwardFoldAlgorithm().analyze(joints: joints).isCorrect)
    }
}

final class Wave4PoseAlgorithmTests: XCTestCase {

    typealias Joints = PoseAlgorithmTests.Joints

    private struct PoseCase {
        let key: String
        let valid: Joints
        let invalid: Joints
    }

    @MainActor
    func testAll38LibraryPosesSupportLiveFormCheck() {
        XCTAssertEqual(YogaLibrary.poses.count, 38)
        for pose in YogaLibrary.poses {
            let algo = YogaPoseAnalyzer.getAlgorithm(for: pose.key)
            XCTAssertTrue(algo.supportsLiveFormCheck, "Missing live analyzer for \(pose.key)")
            XCTAssertEqual(algo.targetPoseName, pose.key)
        }
    }

    @MainActor
    func testToleranceLevelControlsBorderlineAcceptanceAndDiagnostics() {
        let joints: Joints = [
            .leftShoulder: CGPoint(x: 0.5434, y: 0.5038),
            .leftElbow: CGPoint(x: 0.62, y: 0.55),
            .leftWrist: CGPoint(x: 0.72, y: 0.60),
            .leftHip: CGPoint(x: 0.50, y: 0.75),
            .leftKnee: CGPoint(x: 0.70, y: 0.75),
            .leftAnkle: CGPoint(x: 0.90, y: 0.75)
        ]
        let algo = SeatedForwardBendAlgorithm()
        let beginner = algo.analyzeDetailed(joints: joints, tolerance: .beginner)
        let intermediate = algo.analyzeDetailed(joints: joints, tolerance: .intermediate)
        let advanced = algo.analyzeDetailed(joints: joints, tolerance: .advanced)

        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "onb.level.advanced"), .advanced)
        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "onb.level.intermediate"), .intermediate)
        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "onb.level.beginner"), .beginner)
        XCTAssertTrue(beginner.isCorrect)
        XCTAssertFalse(intermediate.isCorrect)
        XCTAssertFalse(advanced.isCorrect)
        XCTAssertEqual(beginner.primaryAngle?.vertex, .leftHip)
        XCTAssertEqual(beginner.primaryAngle?.status, .good)
        XCTAssertEqual(advanced.primaryAngle?.status, .adjust)
    }

    @MainActor
    func testAsymmetricTwoLegPosesPickBentRightLeg() {
        let cases: [(key: String, joints: Joints)] = [
            ("pigeon", [
                .leftShoulder: pt(0.45, 0.35), .rightShoulder: pt(0.55, 0.35),
                .leftHip: pt(0.45, 0.72), .leftKnee: pt(0.68, 0.78), .leftAnkle: pt(0.90, 0.84),
                .rightHip: pt(0.50, 0.70), .rightKnee: pt(0.35, 0.72), .rightAnkle: pt(0.48, 0.78)
            ]),
            ("supine_twist", [
                .leftShoulder: pt(0.30, 0.75), .rightShoulder: pt(0.35, 0.75),
                .leftHip: pt(0.55, 0.78), .leftKnee: pt(0.72, 0.78), .leftAnkle: pt(0.90, 0.78),
                .rightHip: pt(0.55, 0.78), .rightKnee: pt(0.58, 0.55), .rightAnkle: pt(0.75, 0.62)
            ]),
            ("seated_twist", [
                .leftShoulder: pt(0.45, 0.35), .rightShoulder: pt(0.60, 0.35),
                .leftHip: pt(0.48, 0.68), .leftKnee: pt(0.68, 0.72), .leftAnkle: pt(0.88, 0.76),
                .rightHip: pt(0.50, 0.65), .rightKnee: pt(0.35, 0.65), .rightAnkle: pt(0.50, 0.80)
            ])
        ]
        for item in cases {
            let res = YogaPoseAnalyzer.getAlgorithm(for: item.key).analyzeDetailed(joints: item.joints, tolerance: .intermediate)
            XCTAssertTrue(res.isCorrect, "\(item.key) asymmetric failed: \(res.feedback)")
            XCTAssertEqual(res.primaryAngle?.vertex, .rightKnee, "\(item.key) should target bent right knee")
        }
    }

    @MainActor
    func testWave4BilateralPosesValidAndInvalid() {
        let cases = floorAndMobilityCases() + standingAndCoreCases()
        XCTAssertEqual(cases.count, 16)
        for item in cases {
            let algo = YogaPoseAnalyzer.getAlgorithm(for: item.key)
            for (sideLabel, skeleton) in [("left", item.valid), ("right", mirrorLR(item.valid))] {
                let res = algo.analyzeDetailed(joints: skeleton, tolerance: .intermediate)
                XCTAssertTrue(res.isCorrect, "\(item.key) \(sideLabel) failed: \(res.feedback)")
                XCTAssertGreaterThanOrEqual(res.accuracy, 0.7, "\(item.key) \(sideLabel) low accuracy")
                XCTAssertFalse(res.jointStates.isEmpty, "\(item.key) \(sideLabel) empty jointStates")
                XCTAssertNotNil(res.primaryAngle, "\(item.key) \(sideLabel) missing primaryAngle")
            }
            XCTAssertFalse(algo.analyzeDetailed(joints: item.invalid, tolerance: .intermediate).isCorrect, "\(item.key) invalid passed")
            XCTAssertFalse(algo.analyzeDetailed(joints: [:], tolerance: .intermediate).isCorrect, "\(item.key) empty passed")
        }
    }

    private func mirrorLR(_ joints: Joints) -> Joints {
        let swap: [VNHumanBodyPoseObservation.JointName: VNHumanBodyPoseObservation.JointName] = [
            .leftShoulder: .rightShoulder, .rightShoulder: .leftShoulder,
            .leftElbow: .rightElbow, .rightElbow: .leftElbow,
            .leftWrist: .rightWrist, .rightWrist: .leftWrist,
            .leftHip: .rightHip, .rightHip: .leftHip,
            .leftKnee: .rightKnee, .rightKnee: .leftKnee,
            .leftAnkle: .rightAnkle, .rightAnkle: .leftAnkle
        ]
        var mirrored: Joints = [:]
        for (joint, pt) in joints {
            mirrored[swap[joint] ?? joint] = CGPoint(x: 1.0 - pt.x, y: pt.y)
        }
        return mirrored
    }

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func floorAndMobilityCases() -> [PoseCase] {
        [
            PoseCase(key: "corpse",
                     valid: [.leftWrist: pt(0.20, 0.80), .leftElbow: pt(0.25, 0.80), .leftShoulder: pt(0.30, 0.78),
                             .leftHip: pt(0.55, 0.80), .leftKnee: pt(0.72, 0.80), .leftAnkle: pt(0.90, 0.80)],
                     invalid: [.leftWrist: pt(0.20, 0.80), .leftElbow: pt(0.25, 0.70), .leftShoulder: pt(0.30, 0.50),
                               .leftHip: pt(0.55, 0.45), .leftKnee: pt(0.72, 0.65), .leftAnkle: pt(0.90, 0.80)]),
            PoseCase(key: "cat_cow",
                     valid: [.leftWrist: pt(0.30, 0.80), .leftElbow: pt(0.30, 0.65), .leftShoulder: pt(0.30, 0.50),
                             .leftHip: pt(0.65, 0.50), .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)],
                     invalid: [.leftWrist: pt(0.30, 0.20), .leftElbow: pt(0.30, 0.35), .leftShoulder: pt(0.30, 0.50),
                               .leftHip: pt(0.65, 0.50), .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)]),
            PoseCase(key: "seated_twist",
                     valid: [.leftShoulder: pt(0.45, 0.35), .rightShoulder: pt(0.60, 0.35),
                             .leftHip: pt(0.48, 0.65), .leftKnee: pt(0.35, 0.65), .leftAnkle: pt(0.50, 0.80)],
                     invalid: [.leftShoulder: pt(0.45, 0.80), .rightShoulder: pt(0.60, 0.80),
                               .leftHip: pt(0.48, 0.65), .leftKnee: pt(0.35, 0.65), .leftAnkle: pt(0.50, 0.80)]),
            PoseCase(key: "pigeon",
                     valid: [.leftShoulder: pt(0.45, 0.35), .leftHip: pt(0.48, 0.70),
                             .leftKnee: pt(0.35, 0.72), .leftAnkle: pt(0.48, 0.78)],
                     invalid: [.leftShoulder: pt(0.45, 0.35), .leftHip: pt(0.48, 0.70),
                               .leftKnee: pt(0.48, 0.80), .leftAnkle: pt(0.48, 0.92)]),
            PoseCase(key: "thread_the_needle",
                     valid: [.leftWrist: pt(0.55, 0.82), .leftElbow: pt(0.45, 0.80), .leftShoulder: pt(0.35, 0.78),
                             .leftHip: pt(0.65, 0.48), .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)],
                     invalid: [.leftWrist: pt(0.55, 0.82), .leftElbow: pt(0.45, 0.55), .leftShoulder: pt(0.35, 0.30),
                               .leftHip: pt(0.65, 0.48), .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)]),
            PoseCase(key: "happy_baby",
                     valid: [.leftShoulder: pt(0.30, 0.80), .leftElbow: pt(0.35, 0.72), .leftWrist: pt(0.45, 0.55),
                             .leftHip: pt(0.65, 0.80), .leftKnee: pt(0.42, 0.65), .leftAnkle: pt(0.56, 0.48)],
                     invalid: [.leftShoulder: pt(0.30, 0.80), .leftElbow: pt(0.35, 0.80), .leftWrist: pt(0.40, 0.80),
                               .leftHip: pt(0.65, 0.80), .leftKnee: pt(0.78, 0.85), .leftAnkle: pt(0.90, 0.85)]),
            PoseCase(key: "supine_twist",
                     valid: [.leftShoulder: pt(0.30, 0.75), .leftHip: pt(0.55, 0.78),
                             .leftKnee: pt(0.58, 0.55), .leftAnkle: pt(0.75, 0.62)],
                     invalid: [.leftShoulder: pt(0.30, 0.75), .leftHip: pt(0.55, 0.78),
                               .leftKnee: pt(0.72, 0.78), .leftAnkle: pt(0.90, 0.78)]),
            PoseCase(key: "legs_up_wall",
                     valid: [.leftShoulder: pt(0.30, 0.82), .leftHip: pt(0.65, 0.82),
                             .leftKnee: pt(0.65, 0.52), .leftAnkle: pt(0.65, 0.22)],
                     invalid: [.leftShoulder: pt(0.30, 0.82), .leftHip: pt(0.65, 0.82),
                               .leftKnee: pt(0.78, 0.82), .leftAnkle: pt(0.92, 0.82)]),
            PoseCase(key: "neck_release",
                     valid: [.leftShoulder: pt(0.35, 0.50), .rightShoulder: pt(0.65, 0.50), .nose: pt(0.56, 0.30)],
                     invalid: [.leftShoulder: pt(0.35, 0.50), .rightShoulder: pt(0.65, 0.50), .nose: pt(0.50, 0.30)]),
            PoseCase(key: "seated_side_stretch",
                     valid: [.leftShoulder: pt(0.42, 0.45), .leftHip: pt(0.42, 0.75), .leftWrist: pt(0.52, 0.18)],
                     invalid: [.leftShoulder: pt(0.42, 0.45), .leftHip: pt(0.42, 0.75), .leftWrist: pt(0.42, 0.70)])
        ]
    }

    private func standingAndCoreCases() -> [PoseCase] {
        [
            PoseCase(key: "puppy_pose",
                     valid: [.leftWrist: pt(0.15, 0.80), .leftElbow: pt(0.25, 0.80), .leftShoulder: pt(0.35, 0.78),
                             .leftHip: pt(0.65, 0.45), .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)],
                     invalid: [.leftWrist: pt(0.15, 0.80), .leftElbow: pt(0.25, 0.60), .leftShoulder: pt(0.35, 0.30),
                               .leftHip: pt(0.65, 0.45), .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)]),
            PoseCase(key: "lizard_lunge",
                     valid: [.leftAnkle: pt(0.25, 0.85), .leftKnee: pt(0.27, 0.65), .leftHip: pt(0.45, 0.68),
                             .rightHip: pt(0.48, 0.68), .rightKnee: pt(0.65, 0.84), .rightAnkle: pt(0.82, 0.85),
                             .leftShoulder: pt(0.30, 0.56)],
                     invalid: [.leftAnkle: pt(0.25, 0.85), .leftKnee: pt(0.27, 0.65), .leftHip: pt(0.45, 0.68),
                               .rightHip: pt(0.48, 0.68), .rightKnee: pt(0.65, 0.84), .rightAnkle: pt(0.82, 0.85),
                               .leftShoulder: pt(0.45, 0.20)]),
            PoseCase(key: "malasana",
                     valid: [.leftShoulder: pt(0.48, 0.35), .leftHip: pt(0.50, 0.72),
                             .leftKnee: pt(0.35, 0.62), .leftAnkle: pt(0.42, 0.88)],
                     invalid: [.leftShoulder: pt(0.50, 0.20), .leftHip: pt(0.50, 0.50),
                               .leftKnee: pt(0.50, 0.70), .leftAnkle: pt(0.50, 0.90)]),
            PoseCase(key: "low_lunge",
                     valid: [.leftAnkle: pt(0.30, 0.85), .leftKnee: pt(0.32, 0.65), .leftHip: pt(0.48, 0.65),
                             .rightHip: pt(0.50, 0.65), .rightKnee: pt(0.66, 0.85), .rightAnkle: pt(0.84, 0.85),
                             .leftShoulder: pt(0.48, 0.32)],
                     invalid: [.leftAnkle: pt(0.30, 0.85), .leftKnee: pt(0.32, 0.65), .leftHip: pt(0.48, 0.65),
                               .rightHip: pt(0.50, 0.65), .rightKnee: pt(0.66, 0.85), .rightAnkle: pt(0.84, 0.85),
                               .leftShoulder: pt(0.48, 0.70)]),
            PoseCase(key: "sphinx",
                     valid: [.leftShoulder: pt(0.30, 0.60), .leftElbow: pt(0.30, 0.80), .leftWrist: pt(0.15, 0.80),
                             .leftHip: pt(0.60, 0.78), .leftKnee: pt(0.78, 0.80), .leftAnkle: pt(0.95, 0.80)],
                     invalid: [.leftShoulder: pt(0.30, 0.78), .leftElbow: pt(0.30, 0.80), .leftWrist: pt(0.15, 0.80),
                               .leftHip: pt(0.60, 0.78), .leftKnee: pt(0.78, 0.80), .leftAnkle: pt(0.95, 0.80)]),
            PoseCase(key: "standing_forward_fold",
                     valid: [.leftShoulder: pt(0.35, 0.68), .leftHip: pt(0.50, 0.50),
                             .leftKnee: pt(0.50, 0.72), .leftAnkle: pt(0.50, 0.94)],
                     invalid: [.leftShoulder: pt(0.50, 0.20), .leftHip: pt(0.50, 0.50),
                               .leftKnee: pt(0.50, 0.72), .leftAnkle: pt(0.50, 0.94)])
        ]
    }

    @MainActor
    func testIsotropicPortrait9x16AspectRatioPreventsAngleDistortion() {
        let aspect: CGFloat = 9.0 / 16.0
        let ctx = PoseAnalysisContext(aspectRatio: aspect)

        // True 90-degree knee bend in 9:16 portrait pixel space:
        // dx in X = 0.20 * (9/16) = 0.1125, dy in Y = 0.1125 -> 45 deg diagonal each leg = 90 deg vertex!
        let hip = pt(0.50 - 0.20, 0.50 - 0.1125)
        let knee = pt(0.50, 0.50)
        let ankle = pt(0.50 + 0.20, 0.50 - 0.1125)
        XCTAssertEqual(hip.angle(to: knee, p3: ankle, aspectRatio: aspect), 90.0, accuracy: 0.5)
        XCTAssertEqual(knee.angle(to: knee, p3: knee, aspectRatio: aspect), 0.0, accuracy: 0.001)

        // True 90-degree inverted-V Downward Dog in 9:16 with collinear wrist-shoulder-hip must pass Advanced tolerance (max 105 deg).
        let dogJoints: Joints = [
            .leftWrist: pt(0.50 - 0.36, 0.40 + 0.2025),
            .leftShoulder: pt(0.50 - 0.20, 0.40 + 0.1125),
            .leftHip: pt(0.50, 0.40),
            .leftAnkle: pt(0.50 + 0.20, 0.40 + 0.1125)
        ]
        let dogRes = DownwardDogAlgorithm().analyzeDetailed(joints: dogJoints, tolerance: .advanced, context: ctx)
        XCTAssertTrue(dogRes.isCorrect, "Isotropic 90° Downward Dog should pass advanced tolerance: \(dogRes.feedback)")
        XCTAssertEqual(dogRes.primaryAngle?.degrees ?? 0, 90.0, accuracy: 1.0)

        // True 90-degree V Boat in 9:16 must pass Intermediate tolerance.
        let boatJoints: Joints = [
            .leftShoulder: pt(0.50 - 0.20, 0.65 - 0.1125),
            .leftHip: pt(0.50, 0.65),
            .leftKnee: pt(0.50 + 0.12, 0.65 - 0.0675),
            .leftAnkle: pt(0.50 + 0.24, 0.65 - 0.135)
        ]
        let boatRes = BoatAlgorithm().analyzeDetailed(joints: boatJoints, tolerance: .intermediate, context: ctx)
        XCTAssertTrue(boatRes.isCorrect, "Isotropic 90° Boat should pass: \(boatRes.feedback)")
        XCTAssertEqual(boatRes.primaryAngle?.degrees ?? 0, 90.0, accuracy: 1.0)
    }

    @MainActor
    func testConfidenceSelectionPrefersHigherConfidenceRightSide() {
        let joints: Joints = [
            // Low-confidence occluded left side (bent wrong)
            .leftShoulder: pt(0.45, 0.35),
            .leftHip: pt(0.45, 0.60),
            .leftKnee: pt(0.65, 0.72),
            .leftAnkle: pt(0.45, 0.90),
            // High-confidence straight right side
            .rightShoulder: pt(0.55, 0.20),
            .rightHip: pt(0.55, 0.50),
            .rightKnee: pt(0.55, 0.75),
            .rightAnkle: pt(0.55, 0.95)
        ]
        let confidences: [VNHumanBodyPoseObservation.JointName: Float] = [
            .leftShoulder: 0.22, .leftHip: 0.22, .leftKnee: 0.22, .leftAnkle: 0.22,
            .rightShoulder: 0.95, .rightHip: 0.95, .rightKnee: 0.95, .rightAnkle: 0.95
        ]
        let res = TadasanaAlgorithm().analyzeDetailed(
            joints: joints,
            tolerance: .intermediate,
            context: PoseAnalysisContext(aspectRatio: 1.0, confidences: confidences)
        )
        XCTAssertTrue(res.isCorrect)
        XCTAssertEqual(res.primaryAngle?.vertex, .rightKnee)
    }

    @MainActor
    func testFalsePositiveRejectionsAndOccludedArmTolerance() {
        // Standing upright must fail Plank
        let standing: Joints = [
            .leftShoulder: pt(0.50, 0.20), .leftElbow: pt(0.50, 0.35), .leftWrist: pt(0.50, 0.50),
            .leftHip: pt(0.50, 0.52), .leftKnee: pt(0.50, 0.74), .leftAnkle: pt(0.50, 0.95)
        ]
        XCTAssertFalse(PlankAlgorithm().analyze(joints: standing).isCorrect)

        // Lying flat (Savasana) must fail Plank
        let supine: Joints = [
            .leftWrist: pt(0.20, 0.80), .leftElbow: pt(0.25, 0.80), .leftShoulder: pt(0.30, 0.78),
            .leftHip: pt(0.55, 0.80), .leftKnee: pt(0.72, 0.80), .leftAnkle: pt(0.90, 0.80)
        ]
        XCTAssertFalse(PlankAlgorithm().analyze(joints: supine).isCorrect)

        // Warrior II with arms hanging at sides must fail
        let warriorIIArmsDown: Joints = [
            .leftHip: pt(0.35, 0.50), .leftKnee: pt(0.25, 0.72), .leftAnkle: pt(0.25, 0.95),
            .rightHip: pt(0.55, 0.50), .rightKnee: pt(0.70, 0.72), .rightAnkle: pt(0.85, 0.95),
            .leftShoulder: pt(0.38, 0.24), .rightShoulder: pt(0.52, 0.24),
            .leftWrist: pt(0.38, 0.52), .rightWrist: pt(0.52, 0.52)
        ]
        XCTAssertFalse(VirabhadrasanaIIAlgorithm().analyze(joints: warriorIIArmsDown).isCorrect)

        // Sitting upright in a chair must fail Cobra and Sphinx
        let seated: Joints = [
            .leftShoulder: pt(0.45, 0.30), .leftElbow: pt(0.48, 0.48), .leftWrist: pt(0.52, 0.62),
            .leftHip: pt(0.45, 0.62), .leftKnee: pt(0.62, 0.62), .leftAnkle: pt(0.62, 0.92)
        ]
        XCTAssertFalse(CobraAlgorithm().analyze(joints: seated).isCorrect)
        XCTAssertFalse(SphinxAlgorithm().analyze(joints: seated).isCorrect)

        // Bridge and Thread the Needle must work without occluded elbow/wrist joints
        let bridgeNoArms: Joints = [
            .leftShoulder: pt(0.30, 0.80), .leftHip: pt(0.55, 0.62),
            .leftKnee: pt(0.72, 0.55), .leftAnkle: pt(0.75, 0.85)
        ]
        XCTAssertTrue(BridgeAlgorithm().analyze(joints: bridgeNoArms).isCorrect)

        let needleNoArms: Joints = [
            .leftShoulder: pt(0.35, 0.78), .leftHip: pt(0.65, 0.48),
            .leftKnee: pt(0.65, 0.80), .leftAnkle: pt(0.85, 0.80)
        ]
        XCTAssertTrue(ThreadTheNeedleAlgorithm().analyze(joints: needleNoArms).isCorrect)
    }

    @MainActor
    func testWave5PoseAlgorithmsValidAndInvalidCases() {
        // Butterfly
        let butterflyValid: Joints = [
            .leftShoulder: pt(0.50, 0.30), .leftHip: pt(0.50, 0.62),
            .leftKnee: pt(0.34, 0.72), .leftAnkle: pt(0.46, 0.82)
        ]
        let butterflyInvalid: Joints = [
            .leftShoulder: pt(0.50, 0.30), .leftHip: pt(0.50, 0.62),
            .leftKnee: pt(0.65, 0.62), .leftAnkle: pt(0.85, 0.62)
        ]
        XCTAssertTrue(ButterflyAlgorithm().analyze(joints: butterflyValid).isCorrect)
        XCTAssertFalse(ButterflyAlgorithm().analyze(joints: butterflyInvalid).isCorrect)

        // Side Plank
        let sidePlankValid: Joints = [
            .leftWrist: pt(0.25, 0.80), .leftElbow: pt(0.25, 0.60), .leftShoulder: pt(0.25, 0.40),
            .leftHip: pt(0.52, 0.56), .leftKnee: pt(0.70, 0.66), .leftAnkle: pt(0.86, 0.76)
        ]
        let sidePlankSagging: Joints = [
            .leftWrist: pt(0.25, 0.80), .leftElbow: pt(0.25, 0.60), .leftShoulder: pt(0.25, 0.40),
            .leftHip: pt(0.52, 0.86), .leftKnee: pt(0.70, 0.78), .leftAnkle: pt(0.86, 0.70)
        ]
        XCTAssertTrue(SidePlankAlgorithm().analyze(joints: sidePlankValid).isCorrect)
        XCTAssertFalse(SidePlankAlgorithm().analyze(joints: sidePlankSagging).isCorrect)

        // Bow Pose
        let bowValid: Joints = [
            .leftShoulder: pt(0.30, 0.54), .leftHip: pt(0.50, 0.72),
            .leftKnee: pt(0.68, 0.74), .leftAnkle: pt(0.68, 0.50)
        ]
        let bowFlat: Joints = [
            .leftShoulder: pt(0.25, 0.72), .leftHip: pt(0.50, 0.72),
            .leftKnee: pt(0.72, 0.72), .leftAnkle: pt(0.92, 0.72)
        ]
        XCTAssertTrue(BowPoseAlgorithm().analyze(joints: bowValid).isCorrect)
        XCTAssertFalse(BowPoseAlgorithm().analyze(joints: bowFlat).isCorrect)

        // Warrior III
        let w3Valid: Joints = [
            .leftShoulder: pt(0.25, 0.48), .leftHip: pt(0.50, 0.50),
            .leftKnee: pt(0.68, 0.50), .leftAnkle: pt(0.86, 0.50),
            .rightHip: pt(0.50, 0.50), .rightKnee: pt(0.50, 0.72), .rightAnkle: pt(0.50, 0.94)
        ]
        let w3Standing: Joints = [
            .leftShoulder: pt(0.45, 0.22), .leftHip: pt(0.45, 0.52),
            .leftKnee: pt(0.45, 0.74), .leftAnkle: pt(0.45, 0.94),
            .rightHip: pt(0.55, 0.52), .rightKnee: pt(0.55, 0.74), .rightAnkle: pt(0.55, 0.94)
        ]
        XCTAssertTrue(WarriorIIIAlgorithm().analyze(joints: w3Valid).isCorrect)
        XCTAssertFalse(WarriorIIIAlgorithm().analyze(joints: w3Standing).isCorrect)

        // Wide-Legged Fold
        let wideValid: Joints = [
            .leftShoulder: pt(0.46, 0.74), .leftHip: pt(0.46, 0.48),
            .leftKnee: pt(0.36, 0.70), .leftAnkle: pt(0.26, 0.92),
            .rightHip: pt(0.56, 0.48), .rightKnee: pt(0.66, 0.70), .rightAnkle: pt(0.76, 0.92)
        ]
        let wideUpright: Joints = [
            .leftShoulder: pt(0.45, 0.20), .leftHip: pt(0.45, 0.50),
            .leftKnee: pt(0.44, 0.72), .leftAnkle: pt(0.43, 0.92),
            .rightHip: pt(0.55, 0.50), .rightKnee: pt(0.56, 0.72), .rightAnkle: pt(0.57, 0.92)
        ]
        XCTAssertTrue(WideLeggedFoldAlgorithm().analyze(joints: wideValid).isCorrect)
        XCTAssertFalse(WideLeggedFoldAlgorithm().analyze(joints: wideUpright).isCorrect)

        // Eagle Pose
        let eagleValid: Joints = [
            .leftHip: pt(0.48, 0.52), .leftKnee: pt(0.42, 0.68), .leftAnkle: pt(0.50, 0.80),
            .rightHip: pt(0.52, 0.52), .rightKnee: pt(0.59, 0.72), .rightAnkle: pt(0.50, 0.92),
            .leftWrist: pt(0.48, 0.36), .rightWrist: pt(0.52, 0.36)
        ]
        let eagleStandingWide: Joints = [
            .leftHip: pt(0.35, 0.52), .leftKnee: pt(0.35, 0.72), .leftAnkle: pt(0.35, 0.92),
            .rightHip: pt(0.65, 0.52), .rightKnee: pt(0.65, 0.72), .rightAnkle: pt(0.65, 0.92),
            .leftWrist: pt(0.20, 0.36), .rightWrist: pt(0.80, 0.36)
        ]
        XCTAssertTrue(EaglePoseAlgorithm().analyze(joints: eagleValid).isCorrect)
        XCTAssertFalse(EaglePoseAlgorithm().analyze(joints: eagleStandingWide).isCorrect)
    }
}
