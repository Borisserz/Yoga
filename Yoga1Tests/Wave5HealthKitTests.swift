import XCTest
@testable import Yoga1

final class Wave5HealthKitTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.wave5hk.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
    }

    func testHealthKitSyncedSessionIdDeduplicationAndCap() {
        let first = UUID()
        let second = UUID()
        XCTAssertFalse(HealthKitManager.isSessionSynced(first, defaults: defaults))
        XCTAssertFalse(HealthKitManager.isSessionSynced(second, defaults: defaults))

        HealthKitManager.recordSyncedSessionId(first, defaults: defaults)
        XCTAssertTrue(HealthKitManager.isSessionSynced(first, defaults: defaults))
        XCTAssertFalse(HealthKitManager.isSessionSynced(second, defaults: defaults))

        // Recording the same ID twice must not duplicate entries.
        HealthKitManager.recordSyncedSessionId(first, defaults: defaults)
        let storedAfterDuplicate = defaults.stringArray(forKey: HealthKitManager.syncedSessionIdsDefaultsKey) ?? []
        XCTAssertEqual(storedAfterDuplicate, [first.uuidString])

        // Exceeding 500 tracked IDs retains only the latest 500.
        var generated: [UUID] = []
        for _ in 0..<510 {
            let id = UUID()
            generated.append(id)
            HealthKitManager.recordSyncedSessionId(id, defaults: defaults)
        }
        let capped = defaults.stringArray(forKey: HealthKitManager.syncedSessionIdsDefaultsKey) ?? []
        XCTAssertEqual(capped.count, 500)
        XCTAssertFalse(HealthKitManager.isSessionSynced(first, defaults: defaults))
        XCTAssertFalse(HealthKitManager.isSessionSynced(generated[0], defaults: defaults))
        XCTAssertTrue(HealthKitManager.isSessionSynced(generated[509], defaults: defaults))
    }

    @MainActor
    func testHealthKitAutoSyncDefaultsAndReset() {
        let standard = UserDefaults.standard
        let priorAutoSync = standard.object(forKey: HealthKitManager.autoSyncDefaultsKey)
        let priorSyncedIds = standard.object(forKey: HealthKitManager.syncedSessionIdsDefaultsKey)
        let manager = HealthKitManager.shared
        let priorInMemoryAutoSync = manager.autoSyncEnabled
        defer {
            if let priorAutoSync {
                standard.set(priorAutoSync, forKey: HealthKitManager.autoSyncDefaultsKey)
            } else {
                standard.removeObject(forKey: HealthKitManager.autoSyncDefaultsKey)
            }
            if let priorSyncedIds {
                standard.set(priorSyncedIds, forKey: HealthKitManager.syncedSessionIdsDefaultsKey)
            } else {
                standard.removeObject(forKey: HealthKitManager.syncedSessionIdsDefaultsKey)
            }
            manager.autoSyncEnabled = priorInMemoryAutoSync
        }

        manager.resetSyncedState()
        XCTAssertTrue(manager.autoSyncEnabled)
        XCTAssertNil(standard.object(forKey: HealthKitManager.autoSyncDefaultsKey))
        XCTAssertNil(standard.object(forKey: HealthKitManager.syncedSessionIdsDefaultsKey))

        manager.autoSyncEnabled = false
        XCTAssertEqual(standard.object(forKey: HealthKitManager.autoSyncDefaultsKey) as? Bool, false)

        let id = UUID()
        HealthKitManager.recordSyncedSessionId(id)
        XCTAssertTrue(HealthKitManager.isSessionSynced(id))

        manager.resetSyncedState()
        XCTAssertTrue(manager.autoSyncEnabled)
        XCTAssertFalse(HealthKitManager.isSessionSynced(id))
    }

    func testHealthReadinessEvaluationAndMetricsFormatting() {
        XCTAssertNil(HealthKitManager.evaluateReadiness(sleepHours: nil, hrvMilliseconds: nil))

        let lowSleep = HealthKitManager.evaluateReadiness(sleepHours: 5.5, hrvMilliseconds: 60)
        XCTAssertEqual(lowSleep?.recommendedIntensity, .restore)
        XCTAssertFalse(lowSleep?.headline.contains("health.readiness.") ?? true)
        XCTAssertFalse(lowSleep?.formattedMetrics.isEmpty ?? true)

        let lowHRV = HealthKitManager.evaluateReadiness(sleepHours: 8.0, hrvMilliseconds: 25)
        XCTAssertEqual(lowHRV?.recommendedIntensity, .restore)

        let energize = HealthKitManager.evaluateReadiness(sleepHours: 8.0, hrvMilliseconds: 70)
        XCTAssertEqual(energize?.recommendedIntensity, .energize)
        XCTAssertFalse(energize?.headline.contains("health.readiness.") ?? true)

        let balanced = HealthKitManager.evaluateReadiness(sleepHours: 7.0, hrvMilliseconds: 48)
        XCTAssertEqual(balanced?.recommendedIntensity, .balanced)
        XCTAssertFalse(balanced?.headline.contains("health.readiness.") ?? true)
    }

    @MainActor
    func testFlexibilitySnapshotStoreStoresMetricsOnlyAndPurgesLegacyImages() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FlexMetricsTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let legacyJPEG = tempDir.appendingPathComponent("stretch_legacy.jpg")
        try Data([0xFF, 0xD8, 0xFF]).write(to: legacyJPEG)

        let store = FlexibilitySnapshotStore(directory: tempDir)
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyJPEG.path), "Legacy JPEG files must be purged on init")

        let now = Date()
        let earlier = now.addingTimeInterval(-3 * 86_400)
        store.saveSnapshot(poseKey: "downward_dog", accuracy: 76, primaryAngleDegrees: 72, date: earlier)
        store.saveSnapshot(poseKey: "downward_dog", accuracy: 88, primaryAngleDegrees: 84, date: now)

        let files = try FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil)
        XCTAssertTrue(files.allSatisfy { $0.pathExtension.lowercased() != "jpg" && $0.pathExtension.lowercased() != "jpeg" })

        let comp = try XCTUnwrap(store.comparison(for: "downward_dog", timeframe: .sevenDays, sessions: [], now: now))
        XCTAssertEqual(comp.accuracyDelta, 12)
        XCTAssertEqual(comp.angleDelta, 12)
        XCTAssertTrue(comp.hasDistinctPair)

        store.deleteAll()
        XCTAssertTrue(store.snapshots.isEmpty)
    }
}
