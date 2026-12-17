import XCTest
@testable import Yoga1

final class AppStatePersistenceTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaAvatarTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    @MainActor
    func testDisplayNamePersistsAcrossRestarts() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let first = AppState(defaults: defaults, avatarStorage: avatarStorage)
        first.updateProfile(name: "  Maya  ", avatarData: nil, avatarPresetIndex: 2)

        let reloaded = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(reloaded.displayName, "Maya")
        XCTAssertEqual(reloaded.avatarPresetIndex, 2)
    }

    @MainActor
    func testAvatarDataSavesToFileAndNotUserDefaultsSnapshot() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let sampleImage = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let first = AppState(defaults: defaults, avatarStorage: avatarStorage)
        first.updateProfile(name: "Boris", avatarData: sampleImage, avatarPresetIndex: 0)

        let reloaded = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(reloaded.avatarData, sampleImage)

        let rawJSON = try XCTUnwrap(defaults.data(forKey: "yoga_app_state_v2"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: rawJSON) as? [String: Any])
        XCTAssertNil(object["avatarData"], "Avatar binary should live on disk, not inside UserDefaults JSON")
    }

    @MainActor
    func testLegacyAvatarDataInUserDefaultsMigratesToFileOnLoad() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let legacyBytes = Data([1, 2, 3, 4, 5])
        let legacyPayload: [String: Any] = [
            "hasCompletedOnboarding": true,
            "earnedAchievements": [],
            "completedMinutes": 15,
            "streakDays": 2,
            "moodKey": "mood.calm",
            "journalEntries": [],
            "sessions": [],
            "totalXP": 150,
            "lastSessionScore": 0,
            "onboardingLevelKey": "onb.level.beginner",
            "onboardingGoalKey": "onb.goal.flexibility",
            "avatarData": legacyBytes.base64EncodedString()
        ]
        let encoded = try JSONSerialization.data(withJSONObject: legacyPayload)
        defaults.set(encoded, forKey: "yoga_app_state_v2")

        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(app.avatarData, legacyBytes)
        XCTAssertEqual(avatarStorage.load(), legacyBytes)
    }

    @MainActor
    func testResetClearsDisplayNameMoodKeyAndAvatarFile() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let sampleImage = Data([10, 20, 30])
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.updateProfile(name: "Elena", avatarData: sampleImage, avatarPresetIndex: 4)
        app.updateMoodKey("mood.energized")
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.9)

        app.reset()

        XCTAssertFalse(app.hasCompletedOnboarding)
        XCTAssertEqual(app.displayName, L("Yogi"))
        XCTAssertEqual(app.moodKey, "mood.calm")
        XCTAssertNil(app.avatarData)
        XCTAssertNil(avatarStorage.load())
        XCTAssertEqual(app.completedMinutes, 0)
        XCTAssertEqual(app.totalXP, 0)
    }

    @MainActor
    func testResetClearsLegacyHasCompletedOnboardingKey() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        defaults.set(true, forKey: "hasCompletedOnboarding")
        defaults.set("cached", forKey: "yoga_journal_weekly_reflection_v1")
        defaults.set(true, forKey: AIProxyService.consentDefaultsKey)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertTrue(app.hasCompletedOnboarding)

        app.reset()

        let reloaded = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertFalse(reloaded.hasCompletedOnboarding)
        XCTAssertNil(defaults.object(forKey: "hasCompletedOnboarding"))
        XCTAssertNil(defaults.object(forKey: "yoga_journal_weekly_reflection_v1"))
        XCTAssertNil(defaults.object(forKey: AIProxyService.consentDefaultsKey))
    }

    @MainActor
    func testLegacyAvatarMigrationStripsAvatarDataFromUserDefaults() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let legacyBytes = Data([1, 2, 3, 4, 5])
        let legacyPayload: [String: Any] = [
            "hasCompletedOnboarding": true,
            "earnedAchievements": [],
            "completedMinutes": 15,
            "streakDays": 2,
            "moodKey": "mood.calm",
            "journalEntries": [],
            "sessions": [],
            "totalXP": 150,
            "lastSessionScore": 0,
            "onboardingLevelKey": "onb.level.beginner",
            "onboardingGoalKey": "onb.goal.flexibility",
            "avatarData": legacyBytes.base64EncodedString()
        ]
        let encoded = try JSONSerialization.data(withJSONObject: legacyPayload)
        defaults.set(encoded, forKey: "yoga_app_state_v2")

        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        XCTAssertEqual(app.avatarData, legacyBytes)
        XCTAssertEqual(avatarStorage.load(), legacyBytes)

        let rawJSON = try XCTUnwrap(defaults.data(forKey: "yoga_app_state_v2"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: rawJSON) as? [String: Any])
        XCTAssertNil(object["avatarData"], "Migration should strip avatarData from UserDefaults")
    }

    func testAvatarStorageSaveAndDeleteReturnBoolStatus() throws {
        let storage = AvatarStorage(directoryURL: tempDir)
        XCTAssertTrue(storage.delete(), "Deleting when no file exists should succeed")
        XCTAssertTrue(storage.save(Data([1, 2, 3])))
        XCTAssertTrue(storage.delete())
        XCTAssertNil(storage.load())

        let blockingFile = tempDir.appendingPathComponent("not-a-directory")
        try Data([0x01]).write(to: blockingFile)
        let failingStorage = AvatarStorage(directoryURL: blockingFile)
        XCTAssertFalse(failingStorage.save(Data([4, 5, 6])))
    }

    @MainActor
    func testFailedLegacyAvatarMigrationDoesNotStripUserDefaultsAvatarData() throws {
        let blockingFile = tempDir.appendingPathComponent("not-a-directory")
        try Data([0x01]).write(to: blockingFile)
        let failingStorage = AvatarStorage(directoryURL: blockingFile)

        let legacyBytes = Data([7, 8, 9])
        let legacyPayload: [String: Any] = [
            "hasCompletedOnboarding": true,
            "earnedAchievements": [],
            "completedMinutes": 10,
            "streakDays": 1,
            "moodKey": "mood.calm",
            "journalEntries": [],
            "sessions": [],
            "totalXP": 100,
            "lastSessionScore": 0,
            "onboardingLevelKey": "onb.level.beginner",
            "onboardingGoalKey": "onb.goal.flexibility",
            "avatarData": legacyBytes.base64EncodedString()
        ]
        let encoded = try JSONSerialization.data(withJSONObject: legacyPayload)
        defaults.set(encoded, forKey: "yoga_app_state_v2")

        let app = AppState(defaults: defaults, avatarStorage: failingStorage)
        XCTAssertEqual(app.avatarData, legacyBytes)

        let rawJSON = try XCTUnwrap(defaults.data(forKey: "yoga_app_state_v2"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: rawJSON) as? [String: Any])
        XCTAssertNotNil(object["avatarData"], "Failed disk migration must keep UserDefaults backup intact")
    }

    @MainActor
    func testNormalizeStreakResetsExpiredStreakAfterMissedDay() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)

        let calendar = Calendar.current
        let threeDaysAgo = try XCTUnwrap(calendar.date(byAdding: .day, value: -3, to: Date()))
        app.streakDays = 5
        app.lastSessionDate = threeDaysAgo

        app.normalizeStreakIfExpired(referenceDate: Date())
        XCTAssertEqual(app.streakDays, 0)
    }

    @MainActor
    func testCompleteSessionWithoutAccuracyPreservesLastSessionScoreAndRecordsAllPoseKeys() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)

        app.completeSession(minutes: 10, poseKey: "warrior_i", accuracy: 0.92)
        XCTAssertEqual(app.lastSessionScore, 92)

        app.completeSession(minutes: 8, poseKey: "cat_cow", poseKeys: ["cat_cow", "downward_dog", "balasana"], accuracy: nil)
        XCTAssertEqual(app.lastSessionScore, 92)

        let practicedKeys = AchievementDefinition.practicedStudioPoseKeys(for: app.sessions)
        XCTAssertTrue(practicedKeys.contains("warrior_i"))
        XCTAssertTrue(practicedKeys.contains("cat_cow"))
        XCTAssertTrue(practicedKeys.contains("downward_dog"))
        XCTAssertTrue(practicedKeys.contains("balasana"))
    }
}
