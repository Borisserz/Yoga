import XCTest
import AVFoundation
import Vision
@testable import Yoga1

final class CameraManagerTests: XCTestCase {

    func testFrameCounterRespectsStrideAndResets() {
        let counter = FrameCounter()
        XCTAssertFalse(counter.incrementAndCheck(stride: 2))
        XCTAssertTrue(counter.incrementAndCheck(stride: 2))
        XCTAssertFalse(counter.incrementAndCheck(stride: 2))
        XCTAssertTrue(counter.incrementAndCheck(stride: 2))

        counter.reset()
        XCTAssertFalse(counter.incrementAndCheck(stride: 2))
        XCTAssertTrue(counter.incrementAndCheck(stride: 2))
    }

    func testFrameCounterGuardsZeroStride() {
        let counter = FrameCounter()
        XCTAssertTrue(counter.incrementAndCheck(stride: 0))
        XCTAssertTrue(counter.incrementAndCheck(stride: -3))
    }

    @MainActor
    func testCameraManagerStartsWithSafeDefaults() {
        let manager = CameraManager()
        XCTAssertTrue(manager.joints.isEmpty)
        XCTAssertFalse(manager.isAuthorized)
        XCTAssertEqual(manager.authorizationStatus, AVCaptureDevice.authorizationStatus(for: .video))
        XCTAssertEqual(manager.cameraPosition, .front)
    }

    @MainActor
    func testJointSmootherRetainsJointDuringShortOcclusionAndDropsAfterLimit() {
        let smoother = JointSmoother(alpha: 0.5, maxMissedFrames: 2)
        let first = smoother.smooth([.nose: CGPoint(x: 0.5, y: 0.2)])
        XCTAssertNotNil(first[.nose])

        // 2 missed frames keep the joint alive (grace period)
        XCTAssertNotNil(smoother.smooth([:])[.nose])
        XCTAssertNotNil(smoother.smooth([:])[.nose])

        // 3rd missed frame drops it
        XCTAssertNil(smoother.smooth([:])[.nose])
    }

    @MainActor
    func testAICameraSessionEngineStartsInStepBackPrepAndCanSkip() throws {
        let suiteName = "com.borisdev.Yoga.engine.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        let engine = AICameraSessionEngine(poseKey: "tadasana")
        XCTAssertEqual(engine.prepSecondsRemaining, AICameraSessionEngine.initialPrepSeconds)

        // Processing a tick while prepping must not count practice time
        engine.processTickForTesting(joints: [:], app: app)
        XCTAssertEqual(engine.elapsedPracticeSeconds, 0)
        XCTAssertEqual(engine.correctTime, 0)

        engine.skipPrep()
        XCTAssertEqual(engine.prepSecondsRemaining, 0)
    }
}
