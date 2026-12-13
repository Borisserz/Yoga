import Foundation
import UserNotifications

/// Local notification scheduling. Preference persistence follows WorkoutTracker:
/// UserDefaults keys are the source of truth; `refreshSchedules` always honors them
/// (so app-active refresh cannot resurrect a disabled daily reminder / streak shield).
final class NotificationManager {
    static let shared = NotificationManager()

    /// Shared with `NotificationSettingsView` `@AppStorage` (WorkoutTracker Settings pattern).
    enum PrefKey {
        static let dailyEnabled = "notif.dailyEnabled"
        static let streakEnabled = "notif.streakEnabled"
        static let reminderHour = "notif.reminderHour"
        static let reminderMinute = "notif.reminderMinute"
    }

    private init() {}

    private let dailyReminderID = "daily_yoga_reminder"
    private let streakProtectionID = "streak_protection"

    /// Evening hour at which the "don't lose your streak" nudge fires.
    private let streakNudgeHour = 20
    private let streakNudgeMinute = 30

    // MARK: - Persisted preferences

    var isDailyReminderEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: PrefKey.dailyEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: PrefKey.dailyEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: PrefKey.dailyEnabled) }
    }

    var isStreakProtectionEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: PrefKey.streakEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: PrefKey.streakEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: PrefKey.streakEnabled) }
    }

    var reminderHour: Int {
        get {
            if UserDefaults.standard.object(forKey: PrefKey.reminderHour) == nil { return 8 }
            return UserDefaults.standard.integer(forKey: PrefKey.reminderHour)
        }
        set { UserDefaults.standard.set(newValue, forKey: PrefKey.reminderHour) }
    }

    var reminderMinute: Int {
        get {
            if UserDefaults.standard.object(forKey: PrefKey.reminderMinute) == nil { return 0 }
            return UserDefaults.standard.integer(forKey: PrefKey.reminderMinute)
        }
        set { UserDefaults.standard.set(newValue, forKey: PrefKey.reminderMinute) }
    }

    /// Whether the user (or a prior schedule) has persisted a reminder clock time.
    var hasSavedReminderTime: Bool {
        UserDefaults.standard.object(forKey: PrefKey.reminderHour) != nil
    }

    /// Latest known system notification permission (updated via `refreshPermissionStatus`).
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    // MARK: - Authorization

    /// Sync entry used at app launch. Does not auto-schedule — prefs drive `refreshSchedules`.
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] _, error in
            Task { @MainActor [weak self] in
                await self?.refreshPermissionStatus()
            }
            #if DEBUG
            if let error {
                print("Notification permission error: \(error.localizedDescription)")
            }
            #endif
        }
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
            await refreshPermissionStatus()
            return granted
        } catch {
            #if DEBUG
            print("Notification permission error: \(error.localizedDescription)")
            #endif
            await refreshPermissionStatus()
            return false
        }
    }

    func refreshPermissionStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let status = settings.authorizationStatus
            Task { @MainActor [weak self] in
                self?.authorizationStatus = status
            }
        }
    }

    @MainActor
    func refreshPermissionStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func savePreferences(
        dailyEnabled: Bool,
        streakEnabled: Bool,
        hour: Int,
        minute: Int
    ) {
        isDailyReminderEnabled = dailyEnabled
        isStreakProtectionEnabled = streakEnabled
        reminderHour = hour
        reminderMinute = minute
    }

    /// Removes Yoga reminder preferences and all Yoga notification requests.
    func clearYogaNotifications() {
        let defaults = UserDefaults.standard
        [
            PrefKey.dailyEnabled,
            PrefKey.streakEnabled,
            PrefKey.reminderHour,
            PrefKey.reminderMinute
        ].forEach(defaults.removeObject(forKey:))

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [
            dailyReminderID,
            streakProtectionID
        ])
        center.removeDeliveredNotifications(withIdentifiers: [
            dailyReminderID,
            streakProtectionID
        ])
    }

    // MARK: - Smart scheduling

    /// Reschedules from persisted prefs + streak state. Safe to call on every scene `.active`.
    func refreshSchedules(sessions: [SessionRecord], streakDays: Int, practicedToday: Bool) {
        if isDailyReminderEnabled {
            let hour = hasSavedReminderTime ? reminderHour : habitualHour(from: sessions)
            let minute = hasSavedReminderTime ? reminderMinute : 0
            scheduleDailyReminder(hour: hour, minute: minute, persistTime: !hasSavedReminderTime)
        } else {
            cancelDailyReminder()
        }

        if isStreakProtectionEnabled, streakDays >= 1, !practicedToday {
            scheduleStreakProtection(streakDays: streakDays)
        } else {
            cancelStreakProtection()
        }
    }

    /// The hour of day the user practices most often (defaults to 8am).
    func habitualHour(from sessions: [SessionRecord]) -> Int {
        guard !sessions.isEmpty else { return 8 }
        let cal = Calendar.current
        var counts: [Int: Int] = [:]
        for session in sessions.suffix(60) {
            let h = cal.component(.hour, from: session.date)
            counts[h, default: 0] += 1
        }
        return counts.max { $0.value < $1.value }?.key ?? 8
    }

    func scheduleDailyReminder(hour: Int = 8, minute: Int = 0, persistTime: Bool = true) {
        if persistTime {
            reminderHour = hour
            reminderMinute = minute
        }

        let content = UNMutableNotificationContent()
        content.title = L("notif.title")
        content.body = L("notif.body")
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: dailyReminderID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [dailyReminderID])
        center.add(request) { error in
            #if DEBUG
            if let error {
                print("Error scheduling daily notification: \(error.localizedDescription)")
            }
            #endif
        }
    }

    func cancelDailyReminder() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [dailyReminderID])
    }

    /// Schedules a one-off evening reminder so the user doesn't break a streak.
    private func scheduleStreakProtection(streakDays: Int) {
        let content = UNMutableNotificationContent()
        // Loc agent owns catalog entries for these keys.
        content.title = String(localized: "streak.notif.title")
        content.body = String(
            format: String(localized: String.LocalizationValue("streak.notif.body")),
            locale: .current,
            streakDays
        )
        content.sound = .default

        let cal = Calendar.current
        let now = Date()
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = streakNudgeHour
        comps.minute = streakNudgeMinute

        var fireDate = cal.date(from: comps) ?? now
        if fireDate <= now {
            let soon = now.addingTimeInterval(30 * 60)
            fireDate = cal.isDate(soon, inSameDayAs: now) ? soon : now.addingTimeInterval(60)
        }

        let triggerComps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
        let request = UNNotificationRequest(identifier: streakProtectionID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [streakProtectionID])
        center.add(request) { error in
            #if DEBUG
            if let error {
                print("Error scheduling streak notification: \(error.localizedDescription)")
            }
            #endif
        }
    }

    private func cancelStreakProtection() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [streakProtectionID])
    }
}
