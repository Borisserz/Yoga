import Foundation
import SwiftData

/// Idempotent v1 (`UserDefaults`) -> v2 (`SwiftData`) migrator.
/// Leaves the v1 snapshot intact until SwiftData saves cleanly, and deduplicates by UUID.
enum LegacyStateMigrator {
    static let migratedFlagKey = "didMigrateToSwiftDataV2"

    static func migrateIfNeeded(
        app: AppState,
        context: ModelContext,
        defaults: UserDefaults = .standard,
        persistCompletionFlag: Bool = true
    ) {
        guard !defaults.bool(forKey: migratedFlagKey) else { return }

        do {
            let existingSessionIDs = Set(
                try context.fetch(FetchDescriptor<SessionRecordModel>()).map(\.recordId)
            )
            for session in app.sessions where !existingSessionIDs.contains(session.id) {
                let resolvedPoseKeys = session.poseKeys ?? (session.poseKey.map { [$0] } ?? [])
                context.insert(
                    SessionRecordModel(
                        recordId: session.id,
                        date: session.date,
                        durationMinutes: session.durationMinutes,
                        poseKey: session.poseKey,
                        poseKeys: resolvedPoseKeys,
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
            if persistCompletionFlag {
                defaults.set(true, forKey: migratedFlagKey)
            }
        } catch {
            #if DEBUG
            print("SwiftData migration failed: \(error.localizedDescription)")
            #endif
        }
    }

    static func sanctuaryStage(forXP xp: Int) -> Int {
        SanctuaryStage.stage(forXP: xp).rawValue
    }
}
