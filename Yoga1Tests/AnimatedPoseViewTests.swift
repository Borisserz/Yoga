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

        let singleFrameOneAndBase: Set<String> = ["warrior_ii_1", "warrior_ii"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "warrior_ii") { singleFrameOneAndBase.contains($0) },
            ["warrior_ii_1", "warrior_ii"]
        )

        let onlyFrameOne: Set<String> = ["utkatasana_1"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "utkatasana") { onlyFrameOne.contains($0) },
            ["utkatasana_1"]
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
            : ["warrior_ii_1", "warrior_ii"]
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "warrior_ii", exists: lookup),
            expectedWarriorII
        )
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "utkatasana", exists: lookup),
            ["utkatasana_1", "utkatasana"]
        )
        XCTAssertEqual(
            AnimatedPoseView.preferredAssetNames(for: "half_moon", exists: lookup),
            ["half_moon_1", "half_moon"]
        )
    }
}
