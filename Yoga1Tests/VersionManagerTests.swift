import XCTest
@testable import Yoga1

final class VersionManagerTests: XCTestCase {

    @MainActor
    func testFallbackAppStoreURLPointsToLiveListing() {
        XCTAssertEqual(
            VersionManager.fallbackAppStoreURLString,
            "https://apps.apple.com/app/yoga-coach-relax/id6795662863"
        )
    }

    @MainActor
    func testEvaluateReturnsHardSoftAndNoUpdate() {
        let vm = VersionManager.shared
        XCTAssertEqual(vm.evaluate(current: "1.0.0", minimum: "1.1.0", recommended: "1.2.0"), .hardUpdate)
        XCTAssertEqual(vm.evaluate(current: "1.1.0", minimum: "1.1.0", recommended: "1.2.0"), .softUpdate)
        XCTAssertEqual(vm.evaluate(current: "1.2.0", minimum: "1.1.0", recommended: "1.2.0"), .noUpdate)
        XCTAssertEqual(vm.evaluate(current: "2.0", minimum: "", recommended: ""), .noUpdate)
    }
}
