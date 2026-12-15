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
        XCTAssertEqual(SanctuaryStage.seedling.progress(forXP: -10), 0.0, accuracy: 0.001)
        XCTAssertEqual(SanctuaryStage.eternalSanctuary.progress(forXP: 2500), 1.0, accuracy: 0.001)
        XCTAssertEqual(SanctuaryStage.lotusPond.assetName, "sanctuary_stage_4")

        XCTAssertEqual(SanctuaryStage.seedling.nextStage, .stoneCourtyard)
        XCTAssertEqual(SanctuaryStage.stoneCourtyard.nextStage, .bambooGrove)
        XCTAssertEqual(SanctuaryStage.bambooGrove.nextStage, .lotusPond)
        XCTAssertEqual(SanctuaryStage.lotusPond.nextStage, .mistPavilion)
        XCTAssertEqual(SanctuaryStage.mistPavilion.nextStage, .eternalSanctuary)
        XCTAssertNil(SanctuaryStage.eternalSanctuary.nextStage)
    }

    @MainActor
    func testAchievementCatalogHas18UniqueAchievements() {
        let all = AchievementDefinition.allAchievements
        XCTAssertEqual(all.count, 18)
        XCTAssertEqual(Set(all.map(\.id)).count, 18)
    }

    @MainActor
    func testCompletingSessionsUnlocksNewV2Achievements() throws {
        let suiteName = "com.borisdev.Yoga.ach.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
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

    @MainActor
    func testNonStudioPoseKeysDoNotCountTowardPoseCount() throws {
        let suiteName = "com.borisdev.Yoga.ach.posecount.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        for key in ["breath.box", "breath.deep", "breath.fire", "custom.session", "meditation.calm"] {
            app.completeSession(minutes: 5, poseKey: key)
        }

        let poseExplorer5 = AchievementDefinition.allAchievements.first { $0.id == "achievement.mastery_5" }
        XCTAssertEqual(poseExplorer5?.progress(for: app) ?? -1, 0.0, accuracy: 0.001)
        XCTAssertFalse(app.earnedAchievements.contains("achievement.mastery_5"))

        let realPoses = Array(YogaLibrary.poses.prefix(5).map(\.key))
        for poseKey in realPoses.dropLast() {
            app.completeSession(minutes: 5, poseKey: poseKey)
        }
        XCTAssertEqual(poseExplorer5?.progress(for: app) ?? -1, 0.8, accuracy: 0.001)
        XCTAssertFalse(app.earnedAchievements.contains("achievement.mastery_5"))

        if let fifthPose = realPoses.last {
            app.completeSession(minutes: 5, poseKey: fifthPose)
        }
        XCTAssertTrue(app.earnedAchievements.contains("achievement.mastery_5"))
        XCTAssertEqual(poseExplorer5?.progress(for: app) ?? -1, 1.0, accuracy: 0.001)
    }

    @MainActor
    func testPracticedStudioPoseKeysFiltersNonStudioSessions() {
        let sessions = [
            SessionRecord(durationMinutes: 5, poseKey: "vrksasana"),
            SessionRecord(durationMinutes: 5, poseKey: "vrksasana"),
            SessionRecord(durationMinutes: 5, poseKey: "breath.box"),
            SessionRecord(durationMinutes: 5, poseKey: "meditation.calm"),
            SessionRecord(durationMinutes: 5, poseKey: nil),
            SessionRecord(durationMinutes: 5, poseKey: "balasana")
        ]

        let keys = AchievementDefinition.practicedStudioPoseKeys(for: sessions)
        XCTAssertEqual(keys, Set(["vrksasana", "balasana"]))
    }

    @MainActor
    func testEarlyYogiAndNightOwlUnlockAtFixedHours() throws {
        let suiteName = "com.borisdev.Yoga.ach.hours.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        app.sessions = [SessionRecord(durationMinutes: 10, poseKey: "tadasana")]

        let cal = Calendar.current
        let morningDate = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 7, minute: 30)))
        let nineAMDate = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9, minute: 0)))
        let eveningDate = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 20, minute: 45)))
        let nightDate = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 21, minute: 15)))

        let earlyKeys = AchievementDefinition.newlyUnlockedKeys(for: app, at: morningDate)
        XCTAssertTrue(earlyKeys.contains("achievement.early_yogi"))
        XCTAssertFalse(earlyKeys.contains("achievement.night_owl"))

        let nineAMKeys = AchievementDefinition.newlyUnlockedKeys(for: app, at: nineAMDate)
        XCTAssertFalse(nineAMKeys.contains("achievement.early_yogi"))

        let eveningKeys = AchievementDefinition.newlyUnlockedKeys(for: app, at: eveningDate)
        XCTAssertFalse(eveningKeys.contains("achievement.night_owl"))

        let nightKeys = AchievementDefinition.newlyUnlockedKeys(for: app, at: nightDate)
        XCTAssertTrue(nightKeys.contains("achievement.night_owl"))
        XCTAssertFalse(nightKeys.contains("achievement.early_yogi"))
    }

    @MainActor
    func testAchievementProgressClampsBoundsAndEarnedStatus() throws {
        let suiteName = "com.borisdev.Yoga.ach.prog.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        app.completedMinutes = -15
        app.totalXP = -100
        app.streakDays = -3

        let minutes60 = try XCTUnwrap(AchievementDefinition.allAchievements.first { $0.id == "achievement.minutes_60" })
        let grove = try XCTUnwrap(AchievementDefinition.allAchievements.first { $0.id == "achievement.sanctuary_grove" })
        let streak7 = try XCTUnwrap(AchievementDefinition.allAchievements.first { $0.id == "achievement.streak_7" })
        let zen = try XCTUnwrap(AchievementDefinition.allAchievements.first { $0.id == "achievement.zen" })

        XCTAssertEqual(minutes60.progress(for: app), 0.0, accuracy: 0.001)
        XCTAssertEqual(grove.progress(for: app), 0.0, accuracy: 0.001)
        XCTAssertEqual(streak7.progress(for: app), 0.0, accuracy: 0.001)

        app.completedMinutes = 30
        XCTAssertEqual(minutes60.progress(for: app), 0.5, accuracy: 0.001)

        app.unlockAchievement("achievement.zen")
        XCTAssertEqual(zen.progress(for: app), 1.0, accuracy: 0.001)
    }

    func testGuidedPrepLogicTransitionsBetweenPoses() {
        XCTAssertEqual(GuidedPrepLogic.defaultPrepSeconds, 5)
        XCTAssertFalse(GuidedPrepLogic.shouldEnterPrep(nextIndex: 0, totalPoses: 3))
        XCTAssertTrue(GuidedPrepLogic.shouldEnterPrep(nextIndex: 1, totalPoses: 3))
        XCTAssertTrue(GuidedPrepLogic.shouldEnterPrep(nextIndex: 2, totalPoses: 3))
        XCTAssertFalse(GuidedPrepLogic.shouldEnterPrep(nextIndex: 3, totalPoses: 3))
        XCTAssertFalse(GuidedPrepLogic.shouldEnterPrep(nextIndex: 1, totalPoses: 1))
        XCTAssertFalse(GuidedPrepLogic.shouldEnterPrep(nextIndex: -1, totalPoses: 3))
    }
}
