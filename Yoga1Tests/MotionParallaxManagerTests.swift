import XCTest
@testable import Yoga1

final class MotionParallaxManagerTests: XCTestCase {

    func testNormalizedTiltClampingAndNeutralPose() {
        let neutral = MotionParallaxManager.normalizedTilt(roll: 0, pitch: 0.65)
        XCTAssertEqual(neutral.x, 0, accuracy: 1e-9)
        XCTAssertEqual(neutral.y, 0, accuracy: 1e-9)

        let half = MotionParallaxManager.normalizedTilt(roll: 0.225, pitch: 0.875)
        XCTAssertEqual(half.x, 0.5, accuracy: 1e-9)
        XCTAssertEqual(half.y, 0.5, accuracy: 1e-9)

        let clampedPositive = MotionParallaxManager.normalizedTilt(roll: 2.0, pitch: 3.0)
        XCTAssertEqual(clampedPositive.x, 1.0, accuracy: 1e-9)
        XCTAssertEqual(clampedPositive.y, 1.0, accuracy: 1e-9)

        let clampedNegative = MotionParallaxManager.normalizedTilt(roll: -2.0, pitch: -2.0)
        XCTAssertEqual(clampedNegative.x, -1.0, accuracy: 1e-9)
        XCTAssertEqual(clampedNegative.y, -1.0, accuracy: 1e-9)
    }

    func testNormalizedTiltGuardsNonFiniteAndInvalidBounds() {
        let nanRoll = MotionParallaxManager.normalizedTilt(roll: .nan, pitch: 0.65)
        XCTAssertEqual(nanRoll.x, 0)
        XCTAssertEqual(nanRoll.y, 0)

        let infPitch = MotionParallaxManager.normalizedTilt(roll: 0.2, pitch: .infinity)
        XCTAssertEqual(infPitch.x, 0)
        XCTAssertEqual(infPitch.y, 0)

        let zeroMax = MotionParallaxManager.normalizedTilt(roll: 0.2, pitch: 0.8, maxRadians: 0)
        XCTAssertEqual(zeroMax.x, 0)
        XCTAssertEqual(zeroMax.y, 0)
    }

    @MainActor
    func testObserverReferenceCountingDoesNotUnderflow() {
        let manager = MotionParallaxManager()
        XCTAssertEqual(manager.activeObserverCount, 0)
        XCTAssertEqual(manager.tiltX, 0)
        XCTAssertEqual(manager.tiltY, 0)

        manager.beginObserving()
        XCTAssertEqual(manager.activeObserverCount, 1)

        manager.beginObserving()
        XCTAssertEqual(manager.activeObserverCount, 2)

        manager.endObserving()
        XCTAssertEqual(manager.activeObserverCount, 1)

        manager.endObserving()
        XCTAssertEqual(manager.activeObserverCount, 0)
        XCTAssertEqual(manager.tiltX, 0)
        XCTAssertEqual(manager.tiltY, 0)

        manager.endObserving()
        XCTAssertEqual(manager.activeObserverCount, 0)
    }
}
