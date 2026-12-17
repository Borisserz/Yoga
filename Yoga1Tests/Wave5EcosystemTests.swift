import XCTest
@testable import Yoga1

final class Wave5EcosystemTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.wave5tests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaWave5Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    // MARK: - YogaDeepLink

    func testDeepLinkParsingAndCanonicalURLs() throws {
        let startURL = try XCTUnwrap(URL(string: "yoga1://start-today"))
        let sanctuaryURL = try XCTUnwrap(URL(string: "yoga1://sanctuary"))
        let builderURL = try XCTUnwrap(URL(string: "yoga1://builder"))
        let breathingURL = try XCTUnwrap(URL(string: "yoga1://breathing"))
        let activePracticeURL = try XCTUnwrap(URL(string: "yoga1://active-practice"))

        XCTAssertEqual(YogaDeepLink.parse(startURL), .startToday)
        XCTAssertEqual(YogaDeepLink.parse(sanctuaryURL), .sanctuary)
        XCTAssertEqual(YogaDeepLink.parse(builderURL), .builder)
        XCTAssertEqual(YogaDeepLink.parse(breathingURL), .breathing)
        XCTAssertEqual(YogaDeepLink.parse(activePracticeURL), .activePractice)

        XCTAssertEqual(YogaDeepLink.startToday.url, startURL)
        XCTAssertEqual(YogaDeepLink.sanctuary.url, sanctuaryURL)
        XCTAssertEqual(YogaDeepLink.builder.url, builderURL)
        XCTAssertEqual(YogaDeepLink.breathing.url, breathingURL)
        XCTAssertEqual(YogaDeepLink.activePractice.url, activePracticeURL)

        let uppercase = try XCTUnwrap(URL(string: "YOGA1://SANCTUARY"))
        XCTAssertEqual(YogaDeepLink.parse(uppercase), .sanctuary)

        let pathFallback = try XCTUnwrap(URL(string: "yoga1:/builder"))
        XCTAssertEqual(YogaDeepLink.parse(pathFallback), .builder)

        let opaqueFallback = try XCTUnwrap(URL(string: "yoga1:breathing"))
        XCTAssertEqual(YogaDeepLink.parse(opaqueFallback), .breathing)

        let wrongScheme = try XCTUnwrap(URL(string: "https://start-today"))
        let unknownHost = try XCTUnwrap(URL(string: "yoga1://unknown-route"))
        XCTAssertNil(YogaDeepLink.parse(wrongScheme))
        XCTAssertNil(YogaDeepLink.parse(unknownHost))
    }

    // MARK: - WidgetDataStore

    func testWidgetDataStoreSaveLoadClearWithIsolatedDefaults() {
        XCTAssertEqual(WidgetDataStore.load(defaults: defaults), .emptyDefault)

        let snapshot = WidgetSanctuarySnapshot(
            streakDays: 7,
            sessionsThisWeek: 4,
            weeklyTargetDays: 5,
            sanctuaryStageRawValue: 3,
            sanctuaryStageTitle: "Bamboo Grove",
            totalXP: 420,
            xpToNextStage: 280,
            practicedToday: true,
            suggestedPracticeTitle: "Evening Flow",
            suggestedMinutes: 15,
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        WidgetDataStore.save(snapshot, defaults: defaults)
        XCTAssertEqual(WidgetDataStore.load(defaults: defaults, now: snapshot.updatedAt), snapshot)

        // Loading after 2+ calendar days should normalize stale practicedToday and streakDays.
        let twoDaysLater = snapshot.updatedAt.addingTimeInterval(2 * 86_400)
        let staleLoaded = WidgetDataStore.load(defaults: defaults, now: twoDaysLater)
        XCTAssertFalse(staleLoaded.practicedToday)
        XCTAssertEqual(staleLoaded.streakDays, 0)

        // Opening app on Day 2 without practicing must still expire streak on Day 3 via lastSessionDate.
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = day1.addingTimeInterval(86_400)
        let day3 = day1.addingTimeInterval(2 * 86_400)
        let crossDaySnapshot = WidgetSanctuarySnapshot(
            streakDays: 4,
            sessionsThisWeek: 2,
            weeklyTargetDays: 4,
            sanctuaryStageRawValue: 2,
            sanctuaryStageTitle: "Stone Courtyard",
            totalXP: 180,
            xpToNextStage: 120,
            practicedToday: false,
            suggestedPracticeTitle: "Daily Flow",
            suggestedMinutes: 10,
            updatedAt: day2,
            lastSessionDate: day1
        )
        let normalizedDay3 = crossDaySnapshot.normalized(at: day3)
        XCTAssertEqual(normalizedDay3.streakDays, 0)

        // Crossing calendar week resets sessionsThisWeek.
        let eightDaysLater = day1.addingTimeInterval(8 * 86_400)
        XCTAssertEqual(crossDaySnapshot.normalized(at: eightDaysLater).sessionsThisWeek, 0)

        WidgetDataStore.clear(defaults: defaults)
        XCTAssertEqual(WidgetDataStore.load(defaults: defaults), .emptyDefault)
    }

    // MARK: - AppState Deep Links & Snapshot Isolation

    @MainActor
    func testAppStateDeepLinkDefersDuringOnboardingAndResetsCleanly() {
        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        XCTAssertFalse(app.hasCompletedOnboarding)
        XCTAssertEqual(app.selectedTab, 0)

        app.handleDeepLink(.breathing)
        XCTAssertEqual(app.pendingDeepLink, .breathing)
        XCTAssertEqual(app.selectedTab, 0, "Tab must not change before onboarding completes")

        app.completeOnboarding()
        XCTAssertTrue(app.hasCompletedOnboarding)
        XCTAssertEqual(app.selectedTab, 2, "Pending breathing deep link should route to tab 2 on onboarding completion")
        XCTAssertEqual(app.pendingDeepLink, .breathing)

        app.handleDeepLink(.sanctuary)
        XCTAssertEqual(app.selectedTab, 0)
        XCTAssertEqual(app.pendingDeepLink, .sanctuary)

        app.handleDeepLink(.activePractice)
        XCTAssertEqual(app.selectedTab, 0)
        XCTAssertEqual(app.pendingDeepLink, .sanctuary, ".activePractice must not clobber active tab or pending route")

        app.reset()
        XCTAssertNil(app.pendingDeepLink)
        XCTAssertEqual(app.selectedTab, 0)
    }

    @MainActor
    func testAppStateBuildWidgetSnapshotAndStandardDefaultsIsolation() {
        let sharedDefaults = WidgetDataStore.sharedDefaults()
        let priorSharedData = sharedDefaults.data(forKey: WidgetDataStore.snapshotKey)
        defer {
            if let priorSharedData {
                sharedDefaults.set(priorSharedData, forKey: WidgetDataStore.snapshotKey)
            } else {
                sharedDefaults.removeObject(forKey: WidgetDataStore.snapshotKey)
            }
        }

        let sentinel = WidgetSanctuarySnapshot(
            streakDays: 99,
            sessionsThisWeek: 6,
            weeklyTargetDays: 7,
            sanctuaryStageRawValue: 6,
            sanctuaryStageTitle: "Eternal Sanctuary",
            totalXP: 2500,
            xpToNextStage: 0,
            practicedToday: true,
            suggestedPracticeTitle: "Sentinel Flow",
            suggestedMinutes: 20,
            updatedAt: Date(timeIntervalSince1970: 1_750_000_000)
        )
        WidgetDataStore.save(sentinel, defaults: sharedDefaults)

        let app = AppState(defaults: defaults, avatarStorage: AvatarStorage(directoryURL: tempDir))
        app.completeOnboarding(weeklyTarget: 4, sessionLength: 15)
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.5)

        let built = app.buildWidgetSnapshot()
        XCTAssertEqual(built.streakDays, 1)
        XCTAssertEqual(built.sessionsThisWeek, 1)
        XCTAssertEqual(built.weeklyTargetDays, 4)
        XCTAssertTrue(built.practicedToday)
        XCTAssertEqual(built.totalXP, 110)
        XCTAssertEqual(built.sanctuaryStageRawValue, SanctuaryStage.stoneCourtyard.rawValue)
        XCTAssertEqual(built.sanctuaryStageTitle, SanctuaryStage.stoneCourtyard.title)
        XCTAssertEqual(built.xpToNextStage, SanctuaryStage.bambooGrove.minimumXP - 110)
        XCTAssertEqual(built.suggestedMinutes, AdaptivePlanEngine.plan(for: app).totalMinutes)
        XCTAssertEqual(built.suggestedPracticeTitle, AdaptivePlanEngine.plan(for: app).title)

        // Stage 6 should yield 0 XP to next stage.
        app.totalXP = SanctuaryStage.eternalSanctuary.minimumXP + 150
        XCTAssertEqual(app.buildWidgetSnapshot().sanctuaryStageRawValue, 6)
        XCTAssertEqual(app.buildWidgetSnapshot().xpToNextStage, 0)

        // Non-standard defaults AppState must not overwrite or clear live shared WidgetDataStore.
        XCTAssertEqual(WidgetDataStore.load(defaults: sharedDefaults, now: sentinel.updatedAt), sentinel)
        app.reset()
        XCTAssertEqual(WidgetDataStore.load(defaults: sharedDefaults, now: sentinel.updatedAt), sentinel)
    }

    // MARK: - LiveActivityManager Helpers

    func testLiveActivityManagerFormattingAndClamping() {
        XCTAssertEqual(LiveActivityManager.formattedCountdown(-15), "0:00")
        XCTAssertEqual(LiveActivityManager.formattedCountdown(0), "0:00")
        XCTAssertEqual(LiveActivityManager.formattedCountdown(7), "0:07")
        XCTAssertEqual(LiveActivityManager.formattedCountdown(65), "1:05")
        XCTAssertEqual(LiveActivityManager.formattedCountdown(600), "10:00")

        XCTAssertEqual(LiveActivityManager.clampedProgress(-0.4), 0.0, accuracy: 0.0001)
        XCTAssertEqual(LiveActivityManager.clampedProgress(0.45), 0.45, accuracy: 0.0001)
        XCTAssertEqual(LiveActivityManager.clampedProgress(1.8), 1.0, accuracy: 0.0001)
        XCTAssertEqual(LiveActivityManager.clampedProgress(.nan), 0.0, accuracy: 0.0001)
        XCTAssertEqual(LiveActivityManager.clampedProgress(.infinity), 0.0, accuracy: 0.0001)
    }

    func testLiveActivityManagerThrottleLogic() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertFalse(
            LiveActivityManager.shouldThrottleUpdate(
                now: base,
                lastPushDate: nil,
                stepChanged: false,
                pauseChanged: false
            )
        )
        XCTAssertTrue(
            LiveActivityManager.shouldThrottleUpdate(
                now: base.addingTimeInterval(4.9),
                lastPushDate: base,
                stepChanged: false,
                pauseChanged: false
            )
        )
        XCTAssertFalse(
            LiveActivityManager.shouldThrottleUpdate(
                now: base.addingTimeInterval(5.0),
                lastPushDate: base,
                stepChanged: false,
                pauseChanged: false
            )
        )
        XCTAssertFalse(
            LiveActivityManager.shouldThrottleUpdate(
                now: base.addingTimeInterval(0.5),
                lastPushDate: base,
                stepChanged: true,
                pauseChanged: false
            )
        )
        XCTAssertFalse(
            LiveActivityManager.shouldThrottleUpdate(
                now: base.addingTimeInterval(0.5),
                lastPushDate: base,
                stepChanged: false,
                pauseChanged: true
            )
        )
    }

    @MainActor
    func testLiveActivityManagerOwnershipTokenIsolation() {
        let manager = LiveActivityManager.shared
        manager.endAllIfNeeded()
        defer { manager.endAllIfNeeded() }

        let yogaToken = manager.start(
            PracticeActivityStartConfig(
                kind: .yoga,
                title: "Morning Flow",
                totalDurationSeconds: 180,
                stepTitle: "Tadasana",
                stepIndex: 1,
                totalSteps: 3,
                remainingSeconds: 180,
                initialProgress: 0.25,
                isPaused: false
            )
        )
        XCTAssertEqual(manager.activeSessionToken, yogaToken)

        let cameraToken = manager.start(
            PracticeActivityStartConfig(
                kind: .aiCamera,
                title: "Tadasana",
                totalDurationSeconds: 10,
                stepTitle: "Tadasana",
                stepIndex: 1,
                totalSteps: 1,
                remainingSeconds: 10
            )
        )
        XCTAssertNotEqual(cameraToken, yogaToken)
        XCTAssertEqual(manager.activeSessionToken, cameraToken)

        // Ending with stale yoga token or nil must not cancel the active camera session.
        XCTAssertFalse(manager.end(token: yogaToken))
        XCTAssertFalse(manager.end(token: nil))
        XCTAssertEqual(manager.activeSessionToken, cameraToken)

        // Resuming yoga before stale camera stop arrives must not allow camera stop to cancel yoga.
        let resumedYogaToken = manager.start(
            PracticeActivityStartConfig(
                kind: .yoga,
                title: "Morning Flow",
                totalDurationSeconds: 180,
                stepTitle: "Warrior I",
                stepIndex: 2,
                totalSteps: 3,
                remainingSeconds: 120,
                initialProgress: 0.33,
                isPaused: true
            )
        )
        XCTAssertFalse(manager.end(token: cameraToken))
        XCTAssertEqual(manager.activeSessionToken, resumedYogaToken)

        manager.update(
            PracticeActivityStateUpdate(
                stepTitle: "Warrior I",
                stepIndex: 2,
                totalSteps: 3,
                remainingSeconds: 115,
                progress: 0.36,
                isPaused: false
            ),
            token: resumedYogaToken
        )

        XCTAssertTrue(manager.end(token: resumedYogaToken))
        XCTAssertNil(manager.activeSessionToken)
    }
}

extension Wave5EcosystemTests {

    // MARK: - HealthKit 2.0 Classification & Calories

    func testHealthKitPracticeClassificationAndCalories() {
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "tadasana"), .yogaWorkout)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "warrior_i"), .yogaWorkout)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "  Downward_Dog "), .yogaWorkout)

        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: nil), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: ""), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "   "), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "breath.box"), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "  BREATH.deep "), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "meditation.morning_clarity"), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "ambient_relax"), .mindfulSession)
        XCTAssertEqual(HealthKitManager.classifyPractice(poseKey: "mindful_reset"), .mindfulSession)

        XCTAssertEqual(HealthKitManager.estimatedCalories(minutes: 20, kind: .yogaWorkout), 70.0, accuracy: 0.001)
        XCTAssertEqual(HealthKitManager.estimatedCalories(minutes: 1, kind: .yogaWorkout), 3.5, accuracy: 0.001)
        XCTAssertEqual(HealthKitManager.estimatedCalories(minutes: 20, kind: .mindfulSession), 0.0, accuracy: 0.001)
        XCTAssertEqual(HealthKitManager.estimatedCalories(minutes: 0, kind: .yogaWorkout), 0.0, accuracy: 0.001)
        XCTAssertEqual(HealthKitManager.estimatedCalories(minutes: -5, kind: .yogaWorkout), 0.0, accuracy: 0.001)
    }

    // MARK: - Ecosystem Apps Catalog

    func testEcosystemAppsCatalogIntegrity() {
        let apps = EcosystemAppsCatalog.apps
        XCTAssertEqual(apps.count, 3)

        let ids = apps.map(\.id)
        XCTAssertEqual(Set(ids).count, 3)
        XCTAssertEqual(EcosystemAppsCatalog.yogaAppStoreID, "6795662863")
        XCTAssertFalse(ids.contains(EcosystemAppsCatalog.yogaAppStoreID))

        XCTAssertEqual(EcosystemAppsCatalog.developerProfileURL.scheme, "https")
        XCTAssertEqual(EcosystemAppsCatalog.developerProfileURL.host, "apps.apple.com")

        let hexPattern = /^#[0-9A-Fa-f]{6}$/
        for item in apps {
            XCTAssertFalse(item.id.isEmpty)
            XCTAssertFalse(item.name.isEmpty)
            XCTAssertFalse(item.taglineKey.isEmpty)
            let localizedTagline = L(item.taglineKey)
            XCTAssertFalse(localizedTagline.isEmpty)
            XCTAssertNotEqual(localizedTagline, item.taglineKey)
            XCTAssertNotNil(item.accentHex.wholeMatch(of: hexPattern))
            XCTAssertFalse(item.iconSymbol.isEmpty)
            XCTAssertEqual(item.appStoreURL.scheme, "https")
            XCTAssertEqual(item.appStoreURL.host, "apps.apple.com")
            XCTAssertTrue(item.appStoreURL.absoluteString.contains(item.id))
        }
    }

    // MARK: - Privacy Manifest Verification

    func testPrivacyManifestsContainRequiredDeclarations() throws {
        let appManifestURL = try XCTUnwrap(
            Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "Main app bundle must include PrivacyInfo.xcprivacy"
        )
        try assertValidPrivacyManifest(at: appManifestURL, bundleLabel: "Yoga1.app")

        if let plugInsURL = Bundle.main.builtInPlugInsURL {
            let widgetExtURL = plugInsURL.appendingPathComponent("Yoga1Widgets.appex", isDirectory: true)
            if FileManager.default.fileExists(atPath: widgetExtURL.path) {
                let widgetManifestURL = widgetExtURL.appendingPathComponent("PrivacyInfo.xcprivacy")
                XCTAssertTrue(FileManager.default.fileExists(atPath: widgetManifestURL.path), "Yoga1Widgets.appex must include PrivacyInfo.xcprivacy")
                try assertValidPrivacyManifest(at: widgetManifestURL, bundleLabel: "Yoga1Widgets.appex")
            }
        }
    }

    private func assertValidPrivacyManifest(at url: URL, bundleLabel: String) throws {
        let data = try Data(contentsOf: url)
        let rawPlist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        let plist = try XCTUnwrap(rawPlist as? [String: Any], "\(bundleLabel) PrivacyInfo.xcprivacy must be a dictionary")
        let tracking = try XCTUnwrap(plist["NSPrivacyTracking"] as? Bool, "\(bundleLabel) must declare NSPrivacyTracking")
        XCTAssertFalse(tracking, "\(bundleLabel) NSPrivacyTracking must be false")

        let accessedAPIs = try XCTUnwrap(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]], "\(bundleLabel) must declare NSPrivacyAccessedAPITypes")
        let userDefaultsEntry = try XCTUnwrap(
            accessedAPIs.first { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryUserDefaults" },
            "\(bundleLabel) must declare NSPrivacyAccessedAPICategoryUserDefaults"
        )
        let reasons = try XCTUnwrap(userDefaultsEntry["NSPrivacyAccessedAPITypeReasons"] as? [String], "\(bundleLabel) must declare UserDefaults reasons")
        XCTAssertTrue(reasons.contains("CA92.1"), "\(bundleLabel) UserDefaults reasons must contain CA92.1")
        XCTAssertTrue(reasons.contains("1C8F.1"), "\(bundleLabel) UserDefaults reasons must contain 1C8F.1")
    }
}
