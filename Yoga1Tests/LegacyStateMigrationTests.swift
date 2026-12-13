import XCTest
import SwiftData
@testable import Yoga1

final class LegacyStateMigrationTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private var tempDir: URL!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.migration.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("YogaMigration-\(UUID().uuidString)", isDirectory: true)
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
    func testMigrationCopiesSessionsJournalAndSanctuaryXPIdempotently() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let container = try YogaModelContainer.makeContainer(inMemory: true)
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

    @MainActor
    func testAttachedContextMirrorsNewSessionsAndEntriesAndClearsOnReset() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let container = try YogaModelContainer.makeContainer(inMemory: true)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        let context = ModelContext(container)
        app.attachModelContext(context, defaults: defaults)

        app.completeSession(minutes: 8, poseKey: "plank", accuracy: 0.9)
        app.addEntry("Steady plank hold.")
        context.insert(CustomFlowModel(title: "Morning Flow", poseKeys: ["tadasana"], totalMinutes: 5))
        context.insert(CourseDay(dayNumber: 1, isCompleted: true, poseName: "tadasana", durationMinutes: 5))
        try context.save()

        XCTAssertEqual(try context.fetch(FetchDescriptor<SessionRecordModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<JournalEntryModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CustomFlowModel>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CourseDay>()).first?.isCompleted, true)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SanctuaryStateModel>()).first?.gardenXP, app.totalXP)

        app.reset()

        XCTAssertEqual(try context.fetch(FetchDescriptor<SessionRecordModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<JournalEntryModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CustomFlowModel>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SanctuaryStateModel>()).count, 0)
        let days = try context.fetch(FetchDescriptor<CourseDay>())
        XCTAssertEqual(days.count, 1)
        XCTAssertEqual(days.first?.isCompleted, false)
        XCTAssertFalse(defaults.bool(forKey: LegacyStateMigrator.migratedFlagKey))
    }

    @MainActor
    func testMigrationDeduplicatesExistingUUIDsAndPreservesSanctuaryState() throws {
        let avatarStorage = AvatarStorage(directoryURL: tempDir)
        let container = try YogaModelContainer.makeContainer(inMemory: true)
        let app = AppState(defaults: defaults, avatarStorage: avatarStorage)
        app.completeSession(minutes: 10, poseKey: "tadasana", accuracy: 0.8)
        app.completeSession(minutes: 15, poseKey: "cobra", accuracy: 0.9)
        app.addEntry("Already migrated entry.")
        app.addEntry("New entry to migrate.")

        let existingSession = try XCTUnwrap(app.sessions.first)
        let existingEntry = try XCTUnwrap(app.journalEntries.first)

        let context = ModelContext(container)
        context.insert(
            SessionRecordModel(
                recordId: existingSession.id,
                date: existingSession.date,
                durationMinutes: existingSession.durationMinutes,
                poseKey: existingSession.poseKey,
                accuracy: existingSession.accuracy
            )
        )
        context.insert(
            JournalEntryModel(
                entryId: existingEntry.id,
                date: existingEntry.date,
                text: existingEntry.text,
                moodKey: app.moodKey
            )
        )
        context.insert(SanctuaryStateModel(stage: 4, gardenXP: 999))
        try context.save()

        XCTAssertFalse(defaults.bool(forKey: LegacyStateMigrator.migratedFlagKey))

        LegacyStateMigrator.migrateIfNeeded(app: app, context: context, defaults: defaults)

        let sessions = try context.fetch(FetchDescriptor<SessionRecordModel>())
        let entries = try context.fetch(FetchDescriptor<JournalEntryModel>())
        let sanctuary = try context.fetch(FetchDescriptor<SanctuaryStateModel>())

        XCTAssertEqual(sessions.count, 2)
        XCTAssertEqual(Set(sessions.map(\.recordId)), Set(app.sessions.map(\.id)))
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(Set(entries.map(\.entryId)), Set(app.journalEntries.map(\.id)))
        XCTAssertEqual(sanctuary.count, 1)
        XCTAssertEqual(sanctuary.first?.stage, 4)
        XCTAssertEqual(sanctuary.first?.gardenXP, 999)
        XCTAssertTrue(defaults.bool(forKey: LegacyStateMigrator.migratedFlagKey))
    }

    @MainActor
    func testSanctuaryStageThresholds() {
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 0), 1)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 99), 1)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 100), 2)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 349), 2)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 350), 3)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 699), 3)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 700), 4)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 1199), 4)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 1200), 5)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 1999), 5)
        XCTAssertEqual(LegacyStateMigrator.sanctuaryStage(forXP: 2000), 6)
    }
}
