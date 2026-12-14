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
}
