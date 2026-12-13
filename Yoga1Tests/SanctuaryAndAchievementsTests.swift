import XCTest
@testable import Yoga1

final class SanctuaryAndAchievementsTests: XCTestCase {

    @MainActor
    func testSanctuaryStageThresholdsAndProgress() {
        XCTAssertEqual(SanctuaryStage.allCases.count, 6)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 0), .seedling)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 99), .seedling)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 100), .stoneCourtyard)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 350), .bambooGrove)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 700), .lotusPond)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 1200), .mistPavilion)
        XCTAssertEqual(SanctuaryStage.stage(forXP: 2000), .eternalSanctuary)

        XCTAssertEqual(SanctuaryStage.seedling.progress(forXP: 50), 0.5, accuracy: 0.001)
        XCTAssertEqual(SanctuaryStage.eternalSanctuary.progress(forXP: 2500), 1.0, accuracy: 0.001)
        XCTAssertEqual(SanctuaryStage.lotusPond.assetName, "sanctuary_stage_4")
    }

    @MainActor
    func testAchievementCatalogHas18UniqueAchievements() {
        let all = AchievementDefinition.allAchievements
        XCTAssertEqual(all.count, 18)
        XCTAssertEqual(Set(all.map(\.id)).count, 18)
    }

    @MainActor
    func testCompletingSessionsUnlocksNewV2Achievements() {
        let suiteName = "com.borisdev.Yoga.ach.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        app.completeSession(minutes: 60, poseKey: "vrksasana", accuracy: 0.92)

        XCTAssertTrue(app.earnedAchievements.contains("achievement.first_step"))
        XCTAssertTrue(app.earnedAchievements.contains("achievement.minutes_60"))
        XCTAssertTrue(app.earnedAchievements.contains("achievement.ai_precision_90"))
        XCTAssertTrue(app.earnedAchievements.contains("achievement.sanctuary_grove"))
    }
}
