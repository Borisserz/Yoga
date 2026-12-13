import XCTest
@testable import Yoga1

final class AdaptivePlanEngineTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.plan.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaPlan-\(UUID().uuidString)", isDirectory: true)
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
    func testRecommendedIntensityEasesBackAfterGap() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.sessions = [
            SessionRecord(
                date: Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date(),
                durationMinutes: 10
            )
        ]
        app.lastSessionDate = app.sessions.first?.date

        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .restore)
    }

    @MainActor
    func testRecommendedIntensityEnergizesAfterHighAccuracy() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.90)

        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .energize)
    }

    @MainActor
    func testDailyPlanIsDeterministicWithinSameDayAndContainsPoses() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let fixedDate = Date(timeIntervalSince1970: 1_760_000_000)

        let plan1 = AdaptivePlanEngine.plan(for: app, date: fixedDate)
        let plan2 = AdaptivePlanEngine.plan(for: app, date: fixedDate)

        XCTAssertEqual(plan1.poses.map(\.key), plan2.poses.map(\.key))
        XCTAssertGreaterThanOrEqual(plan1.poses.count, 3)
        XCTAssertFalse(plan1.title.isEmpty)
        XCTAssertFalse(plan1.rationaleChips.isEmpty)
    }
}
