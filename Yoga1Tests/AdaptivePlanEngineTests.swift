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

    @MainActor
    func testDailyPlanFollowsPhysiologicalArcOrder() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.onboardingLevelKey = "onb.level.advanced"
        app.sessionLengthMinutes = 24
        let plan = AdaptivePlanEngine.plan(for: app, intensity: .energize, date: Date(timeIntervalSince1970: 1_760_000_000))

        let phases = plan.poses.map(\.arcPhase)
        if let lastWarmup = phases.lastIndex(of: .warmup), let firstMain = phases.firstIndex(of: .main) {
            XCTAssertLessThan(lastWarmup, firstMain)
        }
        if let lastMain = phases.lastIndex(of: .main), let firstPeak = phases.firstIndex(of: .peak) {
            XCTAssertLessThan(lastMain, firstPeak)
        }
        if let lastPeak = phases.lastIndex(of: .peak), let firstCooldown = phases.firstIndex(of: .cooldown) {
            XCTAssertLessThan(lastPeak, firstCooldown)
        }
    }

    @MainActor
    func testDailyPlanRotatesAcrossConsecutiveDaysEvenWithTwoFocusAreas() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.focusAreaKeys = ["onb.focus.back", "onb.focus.hips"]
        app.sessionLengthMinutes = 15

        let cal = Calendar(identifier: .gregorian)
        let day1 = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 9)) ?? Date()
        let day2 = cal.date(from: DateComponents(year: 2026, month: 6, day: 11, hour: 9)) ?? Date()
        let day3 = cal.date(from: DateComponents(year: 2026, month: 6, day: 12, hour: 9)) ?? Date()

        let p1 = AdaptivePlanEngine.plan(for: app, date: day1)
        let p2 = AdaptivePlanEngine.plan(for: app, date: day2)
        let p3 = AdaptivePlanEngine.plan(for: app, date: day3)

        XCTAssertNotEqual(p1.archetype, p2.archetype)
        XCTAssertNotEqual(p2.archetype, p3.archetype)
        XCTAssertNotEqual(p1.poses.map(\.key), p2.poses.map(\.key))
        XCTAssertNotEqual(p2.poses.map(\.key), p3.poses.map(\.key))
    }

    @MainActor
    func testIntensityOverrideChangesArchetypeAndPosesEvenWithFocusAreas() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.focusAreaKeys = ["onb.focus.back", "onb.focus.shoulders"]
        app.onboardingLevelKey = "onb.level.intermediate"
        app.sessionLengthMinutes = 18
        let date = Date(timeIntervalSince1970: 1_760_000_000)

        let restore = AdaptivePlanEngine.plan(for: app, intensity: .restore, date: date)
        let energize = AdaptivePlanEngine.plan(for: app, intensity: .energize, date: date)

        XCTAssertEqual(restore.intensity, .restore)
        XCTAssertEqual(energize.intensity, .energize)
        XCTAssertNotEqual(restore.archetype, energize.archetype)
        XCTAssertNotEqual(restore.poses.map(\.key), energize.poses.map(\.key))
    }

    @MainActor
    func testVariantOffsetCyclesThroughDistinctRoutines() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let date = Date(timeIntervalSince1970: 1_760_000_000)

        let variants = (0..<4).map { offset in
            AdaptivePlanEngine.plan(for: app, intensity: .balanced, variantOffset: offset, date: date)
        }
        let archetypes = Set(variants.compactMap(\.archetype))

        XCTAssertEqual(archetypes.count, 4)
    }

    @MainActor
    func testMoodCheckInAdaptsRecommendedIntensityWhileRespectingGapSafety() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.90)

        app.moodKey = "mood.tired"
        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .restore)

        app.moodKey = "mood.focused"
        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .balanced)

        app.moodKey = "mood.energized"
        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .energize)

        app.sessions = [
            SessionRecord(
                date: Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date(),
                durationMinutes: 10
            )
        ]
        app.lastSessionDate = app.sessions.first?.date
        app.moodKey = "mood.energized"
        XCTAssertEqual(AdaptivePlanEngine.recommendedIntensity(for: app), .restore)
    }

    @MainActor
    func testRecentlyPracticedPosesAreDeprioritized() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.onboardingLevelKey = "onb.level.intermediate"
        app.sessionLengthMinutes = 15
        let date = Date(timeIntervalSince1970: 1_760_000_000)

        let freshPlan = AdaptivePlanEngine.plan(for: app, archetypeOverride: .hipMobilityFlow, date: date)
        let mainKey = freshPlan.poses.first(where: { $0.arcPhase == .main })?.key
        XCTAssertNotNil(mainKey)

        if let mainKey {
            app.sessions = [
                SessionRecord(date: date.addingTimeInterval(-3600), durationMinutes: 12, poseKey: mainKey, poseKeys: [mainKey])
            ]
            let adjusted = AdaptivePlanEngine.plan(for: app, archetypeOverride: .hipMobilityFlow, date: date)
            XCTAssertNotEqual(adjusted.poses.map(\.key), freshPlan.poses.map(\.key))
        }
    }

    @MainActor
    func testAllTwelveArchetypesBuildValidPhysiologicalArcsAcrossLevels() {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let date = Date(timeIntervalSince1970: 1_760_000_000)

        for levelKey in ["onb.level.beginner", "onb.level.intermediate", "onb.level.advanced"] {
            app.onboardingLevelKey = levelKey
            app.sessionLengthMinutes = 18
            for archetype in DailyPracticeArchetype.allCases {
                let plan = AdaptivePlanEngine.plan(for: app, archetypeOverride: archetype, date: date)
                XCTAssertEqual(plan.archetype, archetype)
                XCTAssertGreaterThanOrEqual(plan.poses.count, 3)
                XCTAssertNotNil(plan.breath)
                XCTAssertFalse(plan.title.isEmpty)
                XCTAssertFalse(plan.subtitle?.isEmpty ?? true)
                XCTAssertFalse(plan.styleBadge?.isEmpty ?? true)
                let phases = plan.poses.map(\.arcPhase)
                if let lastWarmup = phases.lastIndex(of: .warmup), let firstMain = phases.firstIndex(of: .main) {
                    XCTAssertLessThan(lastWarmup, firstMain)
                }
                if let lastPeak = phases.lastIndex(of: .peak), let firstCooldown = phases.firstIndex(of: .cooldown) {
                    XCTAssertLessThan(lastPeak, firstCooldown)
                }
            }
        }
    }
}
