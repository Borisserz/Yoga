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
    var lastSessionDate: Date?

    init(
        streakDays: Int,
        sessionsThisWeek: Int,
        weeklyTargetDays: Int,
        sanctuaryStageRawValue: Int,
        sanctuaryStageTitle: String,
        totalXP: Int,
        xpToNextStage: Int,
        practicedToday: Bool,
        suggestedPracticeTitle: String,
        suggestedMinutes: Int,
        updatedAt: Date,
        lastSessionDate: Date? = nil
    ) {
        self.streakDays = streakDays
        self.sessionsThisWeek = sessionsThisWeek
        self.weeklyTargetDays = weeklyTargetDays
        self.sanctuaryStageRawValue = sanctuaryStageRawValue
        self.sanctuaryStageTitle = sanctuaryStageTitle
        self.totalXP = totalXP
        self.xpToNextStage = xpToNextStage
        self.practicedToday = practicedToday
        self.suggestedPracticeTitle = suggestedPracticeTitle
        self.suggestedMinutes = suggestedMinutes
        self.updatedAt = updatedAt
        self.lastSessionDate = lastSessionDate
    }

    static var placeholder: WidgetSanctuarySnapshot {
        WidgetSanctuarySnapshot(
            streakDays: 5,
            sessionsThisWeek: 3,
            weeklyTargetDays: 4,
            sanctuaryStageRawValue: 2,
            sanctuaryStageTitle: "Stone Courtyard",
            totalXP: 180,
            xpToNextStage: 170,
            practicedToday: false,
            suggestedPracticeTitle: "Morning Flow",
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
            sanctuaryStageTitle: "Seedling",
            totalXP: 0,
            xpToNextStage: 100,
            practicedToday: false,
            suggestedPracticeTitle: "Daily Yoga",
            suggestedMinutes: 10,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    func normalized(at referenceDate: Date = Date(), calendar: Calendar = .current) -> WidgetSanctuarySnapshot {
        var copy = self
        let anchorDate = lastSessionDate ?? updatedAt
        if !calendar.isDate(anchorDate, inSameDayAs: referenceDate) {
            copy.practicedToday = false
            let days = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: anchorDate),
                to: calendar.startOfDay(for: referenceDate)
            ).day ?? 0
            if days > 1 {
                copy.streakDays = 0
            }
        }
        if anchorDate < referenceDate && !calendar.isDate(anchorDate, equalTo: referenceDate, toGranularity: .weekOfYear) {
            copy.sessionsThisWeek = 0
        }
        return copy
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

    static func load(defaults: UserDefaults? = nil, now: Date = Date()) -> WidgetSanctuarySnapshot {
        let targetDefaults = defaults ?? sharedDefaults()
        guard let data = targetDefaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(WidgetSanctuarySnapshot.self, from: data) else {
            return .emptyDefault
        }
        return snapshot.normalized(at: now)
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
