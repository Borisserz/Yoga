import XCTest
import AVFoundation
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
    }
}
