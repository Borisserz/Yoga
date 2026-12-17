import XCTest
import Vision
@testable import Yoga1

final class CameraHandsFreeTests: XCTestCase {

    // MARK: - HandsFreeHoldTracker

    func testHoldTrackerProgressTriggerAndCooldown() {
        var tracker = HandsFreeHoldTracker(holdDuration: 1.2, cooldownDuration: 2.0)
        let t0 = Date(timeIntervalSince1970: 1_000)

        let start = tracker.update(isOpenPalmDetected: true, at: t0)
        XCTAssertEqual(start.progress, 0.0, accuracy: 0.001)
        XCTAssertFalse(start.didTrigger)

        let half = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(0.6))
        XCTAssertEqual(half.progress, 0.5, accuracy: 0.001)
        XCTAssertFalse(half.didTrigger)

        let triggered = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(1.2))
        XCTAssertEqual(triggered.progress, 0.0, accuracy: 0.001)
        XCTAssertTrue(triggered.didTrigger)

        // Immediate re-hold during 2.0s cooldown must be ignored.
        let duringCooldown = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(2.0))
        XCTAssertEqual(duringCooldown.progress, 0.0, accuracy: 0.001)
        XCTAssertFalse(duringCooldown.didTrigger)

        // After cooldown expires (t0 + 3.2), a fresh hold begins and triggers again at +1.2s.
        let postCooldownStart = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(3.2))
        XCTAssertEqual(postCooldownStart.progress, 0.0, accuracy: 0.001)
        XCTAssertFalse(postCooldownStart.didTrigger)

        let secondTrigger = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(4.4))
        XCTAssertTrue(secondTrigger.didTrigger)
    }

    func testHoldTrackerResetsWhenPalmDropsEarly() {
        var tracker = HandsFreeHoldTracker(holdDuration: 1.2, cooldownDuration: 2.0)
        let t0 = Date(timeIntervalSince1970: 2_000)

        _ = tracker.update(isOpenPalmDetected: true, at: t0)
        let mid = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(0.6))
        XCTAssertEqual(mid.progress, 0.5, accuracy: 0.001)

        let dropped = tracker.update(isOpenPalmDetected: false, at: t0.addingTimeInterval(0.8))
        XCTAssertEqual(dropped.progress, 0.0, accuracy: 0.001)
        XCTAssertFalse(dropped.didTrigger)

        // Restarting requires full holdDuration again.
        let restarted = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(1.0))
        XCTAssertEqual(restarted.progress, 0.0, accuracy: 0.001)
        XCTAssertFalse(restarted.didTrigger)

        let notYet = tracker.update(isOpenPalmDetected: true, at: t0.addingTimeInterval(1.6))
        XCTAssertEqual(notYet.progress, 0.5, accuracy: 0.001)
        XCTAssertFalse(notYet.didTrigger)
    }

    // MARK: - Open Palm Geometry

    func testOpenPalmDetectorRecognizesExtendedHand() {
        let points = makeOpenPalmPoints(confidence: 0.85)
        XCTAssertTrue(HandsFreeOpenPalmDetector.isOpenPalm(points: points))
    }

    func testOpenPalmDetectorRejectsClosedFist() {
        var points = makeOpenPalmPoints(confidence: 0.9)
        points[.indexTip] = HandJointSample(location: CGPoint(x: 0.43, y: 0.28), confidence: 0.9)
        points[.middleTip] = HandJointSample(location: CGPoint(x: 0.50, y: 0.28), confidence: 0.9)
        points[.ringTip] = HandJointSample(location: CGPoint(x: 0.57, y: 0.28), confidence: 0.9)
        points[.littleTip] = HandJointSample(location: CGPoint(x: 0.63, y: 0.28), confidence: 0.9)
        points[.thumbTip] = HandJointSample(location: CGPoint(x: 0.42, y: 0.25), confidence: 0.9)

        XCTAssertFalse(HandsFreeOpenPalmDetector.isOpenPalm(points: points))
    }

    func testOpenPalmDetectorRejectsLowConfidenceAndMissingWrist() {
        let lowConfidence = makeOpenPalmPoints(confidence: 0.2)
        XCTAssertFalse(HandsFreeOpenPalmDetector.isOpenPalm(points: lowConfidence))

        var missingWrist = makeOpenPalmPoints(confidence: 0.9)
        missingWrist.removeValue(forKey: .wrist)
        XCTAssertFalse(HandsFreeOpenPalmDetector.isOpenPalm(points: missingWrist))
    }

    func testOpenPalmDetectorRequiresAtLeastFourExtendedFingers() {
        var partial = makeOpenPalmPoints(confidence: 0.9)
        // Fold ring, little, and thumb so only 2 fingers remain extended.
        partial[.ringTip] = HandJointSample(location: CGPoint(x: 0.56, y: 0.26), confidence: 0.9)
        partial[.littleTip] = HandJointSample(location: CGPoint(x: 0.62, y: 0.26), confidence: 0.9)
        partial[.thumbTip] = HandJointSample(location: CGPoint(x: 0.40, y: 0.24), confidence: 0.9)

        XCTAssertFalse(HandsFreeOpenPalmDetector.isOpenPalm(points: partial))
    }

    func testOpenPalmDetectorRejectsDistantSmallHand() {
        let distant: [VNHumanHandPoseObservation.JointName: HandJointSample] = [
            .wrist: HandJointSample(location: CGPoint(x: 0.50, y: 0.20), confidence: 0.9),
            .thumbIP: HandJointSample(location: CGPoint(x: 0.48, y: 0.22), confidence: 0.9),
            .thumbTip: HandJointSample(location: CGPoint(x: 0.47, y: 0.24), confidence: 0.9),
            .indexPIP: HandJointSample(location: CGPoint(x: 0.49, y: 0.24), confidence: 0.9),
            .indexTip: HandJointSample(location: CGPoint(x: 0.485, y: 0.28), confidence: 0.9),
            .middlePIP: HandJointSample(location: CGPoint(x: 0.50, y: 0.25), confidence: 0.9),
            .middleTip: HandJointSample(location: CGPoint(x: 0.50, y: 0.29), confidence: 0.9),
            .ringPIP: HandJointSample(location: CGPoint(x: 0.51, y: 0.24), confidence: 0.9),
            .ringTip: HandJointSample(location: CGPoint(x: 0.515, y: 0.28), confidence: 0.9),
            .littlePIP: HandJointSample(location: CGPoint(x: 0.52, y: 0.23), confidence: 0.9),
            .littleTip: HandJointSample(location: CGPoint(x: 0.525, y: 0.27), confidence: 0.9)
        ]
        XCTAssertFalse(HandsFreeOpenPalmDetector.isOpenPalm(points: distant))
    }

    // MARK: - Tolerance & Flow Summary Math

    @MainActor
    func testPoseToleranceMappingFromLevelKeys() {
        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "onb.level.beginner"), .beginner)
        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "onb.level.intermediate"), .intermediate)
        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "onb.level.advanced"), .advanced)
        XCTAssertEqual(PoseToleranceLevel.from(levelKey: "unknown.key"), .beginner)
    }

    func testFlowSummaryAverageAccuracyIgnoresNilAndHandlesEmpty() {
        XCTAssertNil(CameraFlowSummaryMath.averageAccuracy(from: []))

        let guideOnly = [
            CameraFlowPoseScore(poseKey: "pigeon", poseName: "Pigeon", accuracy: nil, completed: true),
            CameraFlowPoseScore(poseKey: "camel", poseName: "Camel", accuracy: nil, completed: false)
        ]
        XCTAssertNil(CameraFlowSummaryMath.averageAccuracy(from: guideOnly))

        let mixed = [
            CameraFlowPoseScore(poseKey: "tadasana", poseName: "Mountain", accuracy: 0.90, completed: true),
            CameraFlowPoseScore(poseKey: "pigeon", poseName: "Pigeon", accuracy: nil, completed: true),
            CameraFlowPoseScore(poseKey: "cobra", poseName: "Cobra", accuracy: 0.25, completed: false),
            CameraFlowPoseScore(poseKey: "warrior_ii", poseName: "Warrior II", accuracy: 0.70, completed: true)
        ]
        let average = CameraFlowSummaryMath.averageAccuracy(from: mixed)
        XCTAssertNotNil(average)
        XCTAssertEqual(average ?? 0, 0.80, accuracy: 0.0001)
    }

    func testFlowSummaryXPMath() {
        XCTAssertEqual(CameraFlowSummaryMath.xpEarned(forSinglePoseScore: nil, supportsLiveCheck: false), 10)
        XCTAssertEqual(CameraFlowSummaryMath.xpEarned(forSinglePoseScore: 100, supportsLiveCheck: true), 30)
        XCTAssertEqual(CameraFlowSummaryMath.xpEarned(minutes: 3, averageAccuracy: 0.5), 40)
        XCTAssertEqual(CameraFlowSummaryMath.xpEarned(minutes: 0, averageAccuracy: nil), 0)
    }

    func testPoseOverlayScaledPointMatchesAspectFillProjection() {
        // Narrow portrait container (390x844) with 9:16 video crops horizontally.
        let narrowSize = CGSize(width: 390, height: 844)
        let centerNarrow = PoseOverlayView.scaledPoint(
            CGPoint(x: 0.5, y: 0.5),
            in: narrowSize,
            videoAspectRatio: 9.0 / 16.0
        )
        XCTAssertEqual(centerNarrow.x, 195.0, accuracy: 0.01)
        XCTAssertEqual(centerNarrow.y, 422.0, accuracy: 0.01)

        let leftEdgeNarrow = PoseOverlayView.scaledPoint(
            CGPoint(x: 0.0, y: 0.0),
            in: narrowSize,
            videoAspectRatio: 9.0 / 16.0
        )
        XCTAssertEqual(leftEdgeNarrow.x, -42.375, accuracy: 0.01)
        XCTAssertEqual(leftEdgeNarrow.y, 0.0, accuracy: 0.01)

        // Wide container (768x1024) with 9:16 video crops vertically.
        let wideSize = CGSize(width: 768, height: 1024)
        let topEdgeWide = PoseOverlayView.scaledPoint(
            CGPoint(x: 0.5, y: 0.0),
            in: wideSize,
            videoAspectRatio: 9.0 / 16.0
        )
        XCTAssertEqual(topEdgeWide.x, 384.0, accuracy: 0.01)
        XCTAssertEqual(topEdgeWide.y, (1024.0 - 768.0 / (9.0 / 16.0)) * 0.5, accuracy: 0.01)

        // Nil aspect ratio maps directly to container bounds.
        let direct = PoseOverlayView.scaledPoint(
            CGPoint(x: 0.25, y: 0.5),
            in: CGSize(width: 200, height: 400),
            videoAspectRatio: nil
        )
        XCTAssertEqual(direct.x, 50.0, accuracy: 0.01)
        XCTAssertEqual(direct.y, 200.0, accuracy: 0.01)
    }

    // MARK: - Stride-6 Counter & Persisted Hands-Free Flag

    func testStrideSixCounterTriggersEverySixthFrame() {
        let counter = FrameCounter()
        let results = (1...12).map { _ in counter.incrementAndCheck(stride: 6) }
        XCTAssertEqual(
            results,
            [false, false, false, false, false, true, false, false, false, false, false, true]
        )
    }

    @MainActor
    func testCameraManagerHandsFreeFlagDefaultsFalseAndPersists() {
        let suiteName = "CameraHandsFreeTests-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Expected isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = CameraManager(defaults: defaults)
        XCTAssertFalse(manager.handsFreeEnabled)
        XCTAssertEqual(manager.handHoldProgress, 0)

        manager.handsFreeEnabled = true
        let reloaded = CameraManager(defaults: defaults)
        XCTAssertTrue(reloaded.handsFreeEnabled)
    }

    // MARK: - Helpers

    private func makeOpenPalmPoints(confidence: Float) -> [VNHumanHandPoseObservation.JointName: HandJointSample] {
        [
            .wrist: HandJointSample(location: CGPoint(x: 0.50, y: 0.20), confidence: confidence),
            .thumbIP: HandJointSample(location: CGPoint(x: 0.37, y: 0.31), confidence: confidence),
            .thumbTip: HandJointSample(location: CGPoint(x: 0.30, y: 0.39), confidence: confidence),
            .indexPIP: HandJointSample(location: CGPoint(x: 0.43, y: 0.42), confidence: confidence),
            .indexTip: HandJointSample(location: CGPoint(x: 0.41, y: 0.58), confidence: confidence),
            .middlePIP: HandJointSample(location: CGPoint(x: 0.50, y: 0.45), confidence: confidence),
            .middleTip: HandJointSample(location: CGPoint(x: 0.50, y: 0.63), confidence: confidence),
            .ringPIP: HandJointSample(location: CGPoint(x: 0.57, y: 0.43), confidence: confidence),
            .ringTip: HandJointSample(location: CGPoint(x: 0.58, y: 0.60), confidence: confidence),
            .littlePIP: HandJointSample(location: CGPoint(x: 0.63, y: 0.38), confidence: confidence),
            .littleTip: HandJointSample(location: CGPoint(x: 0.66, y: 0.53), confidence: confidence)
        ]
    }
}
