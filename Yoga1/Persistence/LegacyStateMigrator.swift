import Foundation
import SwiftData

/// Idempotent v1 (`UserDefaults`) -> v2 (`SwiftData`) migrator.
/// Leaves the v1 snapshot intact until SwiftData saves cleanly, and deduplicates by UUID.
enum LegacyStateMigrator {
    static let migratedFlagKey = "didMigrateToSwiftDataV2"

    static func migrateIfNeeded(
        app: AppState,
        context: ModelContext,
        defaults: UserDefaults = .standard
    ) {
        guard !defaults.bool(forKey: migratedFlagKey) else { return }

        do {
            let existingSessionIDs = Set(
                try context.fetch(FetchDescriptor<SessionRecordModel>()).map(\.recordId)
            )
            for session in app.sessions where !existingSessionIDs.contains(session.id) {
                context.insert(
                    SessionRecordModel(
                        recordId: session.id,
                        date: session.date,
                        durationMinutes: session.durationMinutes,
                        poseKey: session.poseKey,
                        accuracy: session.accuracy
                    )
                )
            }

            let existingEntryIDs = Set(
                try context.fetch(FetchDescriptor<JournalEntryModel>()).map(\.entryId)
            )
            for entry in app.journalEntries where !existingEntryIDs.contains(entry.id) {
                context.insert(
                    JournalEntryModel(
                        entryId: entry.id,
                        date: entry.date,
                        text: entry.text,
                        moodKey: app.moodKey
                    )
                )
            }

            let existingSanctuary = try context.fetch(FetchDescriptor<SanctuaryStateModel>())
            if existingSanctuary.isEmpty {
                let stage = sanctuaryStage(forXP: app.totalXP)
                context.insert(SanctuaryStateModel(stage: stage, gardenXP: app.totalXP))
            }

            if context.hasChanges {
                try context.save()
            }
            defaults.set(true, forKey: migratedFlagKey)
        } catch {
            #if DEBUG
            print("SwiftData migration failed: \(error.localizedDescription)")
            #endif
        }
    }

    static func sanctuaryStage(forXP xp: Int) -> Int {
        switch xp {
        case 2000...: return 6
        case 1200...: return 5
        case 700...: return 4
        case 350...: return 3
        case 100...: return 2
        default: return 1
        }
    }
}
