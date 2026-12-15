import UIKit
import XCTest
@testable import Yoga1

final class AnimatedPoseViewTests: XCTestCase {

    func testPreferredAssetNamesCoversAllFrameCombinations() {
        let fullSet: Set<String> = ["pose_1", "pose_2", "pose"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "pose") { fullSet.contains($0) },
            ["pose_1", "pose_2", "pose"]
        )

        let pairOnly: Set<String> = ["pose_1", "pose_2"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "pose") { pairOnly.contains($0) },
            ["pose_1", "pose_2"]
        )

        let singleFrameOne: Set<String> = ["warrior_ii_1", "warrior_ii"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "warrior_ii") { singleFrameOne.contains($0) },
            ["warrior_ii_1"]
        )

        let baseOnly: Set<String> = ["cobra"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "cobra") { baseOnly.contains($0) },
            ["cobra"]
        )

        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "missing") { _ in false },
            []
        )
    }

    @MainActor
    func testPreferredAssetNamesAgainstBundledCatalog() {
        let lookup: (String) -> Bool = { UIImage(named: $0) != nil }

        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "warrior_i", exists: lookup),
            ["warrior_i_1", "warrior_i_2", "warrior_i"]
        )
        let expectedWarriorII = UIImage(named: "warrior_ii_2") != nil
            ? ["warrior_ii_1", "warrior_ii_2", "warrior_ii"]
            : ["warrior_ii_1"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "warrior_ii", exists: lookup),
            expectedWarriorII
        )
    }
}
