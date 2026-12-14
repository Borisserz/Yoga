import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

nonisolated struct WidgetSanctuarySnapshot: Codable, Equatable, Sendable {
    var streakDays: Int
    var sessionsThisWeek: Int
    var weeklyTargetDays: Int
    var sanctuaryStageRawValue: Int
    var sanctuaryStageTitle: String
    var totalXP: Int
    var xpToNextStage: Int
    var practicedToday: Bool
    var suggestedPracticeTitle: String
    var suggestedMinutes: Int
    var updatedAt: Date

    static var placeholder: WidgetSanctuarySnapshot {
        WidgetSanctuarySnapshot(
            streakDays: 5,
            sessionsThisWeek: 3,
            weeklyTargetDays: 4,
            sanctuaryStageRawValue: 2,
            sanctuaryStageTitle: String(localized: "Sprout"),
            totalXP: 180,
            xpToNextStage: 170,
            practicedToday: false,
            suggestedPracticeTitle: String(localized: "Morning Flow"),
            suggestedMinutes: 10,
            updatedAt: Date()
        )
    }

    static var emptyDefault: WidgetSanctuarySnapshot {
        WidgetSanctuarySnapshot(
            streakDays: 0,
            sessionsThisWeek: 0,
            weeklyTargetDays: 3,
            sanctuaryStageRawValue: 1,
            sanctuaryStageTitle: String(localized: "Seed"),
            totalXP: 0,
            xpToNextStage: 100,
            practicedToday: false,
            suggestedPracticeTitle: String(localized: "Daily Yoga"),
            suggestedMinutes: 10,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }
}

nonisolated enum WidgetDataStore {
    static let appGroupID = "group.com.borisdev.Yoga"
    static let snapshotKey = "yoga_widget_sanctuary_snapshot_v1"

    static func sharedDefaults(suiteName: String = appGroupID) -> UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    static func save(_ snapshot: WidgetSanctuarySnapshot, defaults: UserDefaults? = nil) {
        let targetDefaults = defaults ?? sharedDefaults()
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        targetDefaults.set(data, forKey: snapshotKey)
        if defaults == nil {
            reloadTimelines()
        }
    }

    static func load(defaults: UserDefaults? = nil) -> WidgetSanctuarySnapshot {
        let targetDefaults = defaults ?? sharedDefaults()
        guard let data = targetDefaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(WidgetSanctuarySnapshot.self, from: data) else {
            return .emptyDefault
        }
        return snapshot
    }

    static func clear(defaults: UserDefaults? = nil) {
        let targetDefaults = defaults ?? sharedDefaults()
        targetDefaults.removeObject(forKey: snapshotKey)
        if defaults == nil {
            reloadTimelines()
        }
    }

    private static func reloadTimelines() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
