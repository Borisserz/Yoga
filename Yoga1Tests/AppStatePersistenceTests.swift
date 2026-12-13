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
        XCTAssertEqual(app.displayName, "Yogi")
        XCTAssertEqual(app.moodKey, "mood.calm")
        XCTAssertNil(app.avatarData)
        XCTAssertNil(avatarStorage.load())
        XCTAssertEqual(app.completedMinutes, 0)
        XCTAssertEqual(app.totalXP, 0)
    }
}
