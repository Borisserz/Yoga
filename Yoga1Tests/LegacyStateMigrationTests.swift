import XCTest
import SwiftData
@testable import Yoga1

@MainActor
final class LegacyStateMigrationTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!
    private var avatarStorage: AvatarStorage!
    private var container: ModelContainer!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.migration.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        avatarStorage = AvatarStorage(directoryURL: tempDir)
        container = try YogaModelContainer.makeContainer(inMemory: true)
    }

    override func tearDownWithError() throws {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testMigrationCopiesSessionsJournalAndSanctuaryXPIdempotently() throws {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.completeSession(minutes: 12, poseKey: "vrksasana", accuracy: 0.85)
        app.addEntry("Felt grounded after tree pose.")
        let context = ModelContext(container)

        LegacyStateMigrator.migrateIfNeeded(app: app, context: context, defaults: defaults)
        LegacyStateMigrator.migrateIfNeeded(app: app, context: context, defaults: defaults)

        let sessions = try context.fetch(FetchDescriptor<SessionRecordModel>())
        let entries = try context.fetch(FetchDescriptor<JournalEntryModel>())
        let sanctuary = try context.fetch(FetchDescriptor<SanctuaryStateModel>())

        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.durationMinutes, 12)
        XCTAssertEqual(sessions.first?.poseKey, "vrksasana")
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.text, "Felt grounded after tree pose.")
        XCTAssertEqual(sanctuary.count, 1)
        XCTAssertEqual(sanctuary.first?.gardenXP, app.totalXP)
        XCTAssertTrue(defaults.bool(forKey: LegacyStateMigrator.migratedFlagKey))
    }

    func testAttachedContextMirrorsNewSessionsAndEntriesAndClearsOnReset() throws {
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let context = ModelContext(container)
        app.attachModelContext(context, defaults: defaults)

        app.completeSession(minutes: 8, poseKey: "plank", accuracy: 0.9)
        app.addEntry("Steady plank hold.")

        XCTAssertEqual(try context.fetch(FetchDescriptor<SessionRecordModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<JournalEntryModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SanctuaryStateModel>()).first?.gardenXP, app.totalXP)

        app.reset()

        XCTAssertEqual(try context.fetch(FetchDescriptor<SessionRecordModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<JournalEntryModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SanctuaryStateModel>()).count, 0)
    }
}
