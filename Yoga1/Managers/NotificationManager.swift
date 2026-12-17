import Foundation
import UserNotifications

/// Local notification scheduling. Preference persistence follows WorkoutTracker:
/// UserDefaults keys are the source of truth; `refreshSchedules` always honors them
/// (so app-active refresh cannot resurrect a disabled daily reminder / streak shield).
@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    nonisolated static let deepLinkUserInfoKey = "yogaDeepLink"

    /// Shared with `NotificationSettingsView` `@AppStorage` (WorkoutTracker Settings pattern).
    enum PrefKey {
        static let dailyEnabled = "notif.dailyEnabled"
        static let streakEnabled = "notif.streakEnabled"
        static let reminderHour = "notif.reminderHour"
        static let reminderMinute = "notif.reminderMinute"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    private let dailyReminderID = "daily_yoga_reminder"
    private let streakProtectionID = "streak_protection"

    /// Evening hour at which the "don't lose your streak" nudge fires.
    private let streakNudgeHour = 20
    private let streakNudgeMinute = 30
    private var refreshTask: Task<Void, Never>?

    // MARK: - Persisted preferences

    var isDailyReminderEnabled: Bool {
        get {
            if defaults.object(forKey: PrefKey.dailyEnabled) == nil { return true }
            return defaults.bool(forKey: PrefKey.dailyEnabled)
        }
        set { defaults.set(newValue, forKey: PrefKey.dailyEnabled) }
    }

    var isStreakProtectionEnabled: Bool {
        get {
            if defaults.object(forKey: PrefKey.streakEnabled) == nil { return true }
            return defaults.bool(forKey: PrefKey.streakEnabled)
        }
        set { defaults.set(newValue, forKey: PrefKey.streakEnabled) }
    }

    var reminderHour: Int {
        get {
            if defaults.object(forKey: PrefKey.reminderHour) == nil { return 8 }
            return defaults.integer(forKey: PrefKey.reminderHour)
        }
        set { defaults.set(newValue, forKey: PrefKey.reminderHour) }
    }

    var reminderMinute: Int {
        get {
            if defaults.object(forKey: PrefKey.reminderMinute) == nil { return 0 }
            return defaults.integer(forKey: PrefKey.reminderMinute)
        }
        set { defaults.set(newValue, forKey: PrefKey.reminderMinute) }
    }

    /// Whether the user (or a prior schedule) has persisted a reminder clock time.
    var hasSavedReminderTime: Bool {
        defaults.object(forKey: PrefKey.reminderHour) != nil
    }

    /// Latest known system notification permission (updated via `refreshPermissionStatus`).
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    // MARK: - Authorization

    /// Sync entry used at app launch. Does not auto-schedule — prefs drive `refreshSchedules`.
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] _, error in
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
                .requestAuthorization(options: [.alert, .sound])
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
        refreshTask?.cancel()
        refreshTask = nil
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
    func refreshSchedules(
        sessions: [SessionRecord],
        streakDays: Int,
        practicedToday: Bool,
        preferredTimeKey: String? = nil
    ) {
        if !isDailyReminderEnabled {
            cancelDailyReminder()
        }
        if !isStreakProtectionEnabled || streakDays < 1 || practicedToday {
            cancelStreakProtection()
        }

        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard !Task.isCancelled, let self else { return }
            let status = settings.authorizationStatus
            self.authorizationStatus = status

            guard Self.isAuthorizedStatus(status) else {
                return
            }

            if self.isDailyReminderEnabled {
                let hour = self.hasSavedReminderTime
                    ? self.reminderHour
                    : self.habitualHour(from: sessions, preferredTimeKey: preferredTimeKey)
                let minute = self.hasSavedReminderTime ? self.reminderMinute : 0
                await self.scheduleDailyReminder(hour: hour, minute: minute, persistTime: false)
            }

            guard !Task.isCancelled else { return }

            if self.isStreakProtectionEnabled, streakDays >= 1, !practicedToday {
                await self.scheduleStreakProtection(streakDays: streakDays)
            }
        }
    }

    /// The hour of day the user practices most often (defaults to onboarding preference or 8am).
    func habitualHour(from sessions: [SessionRecord], preferredTimeKey: String? = nil) -> Int {
        Self.habitualHour(from: sessions, preferredTimeKey: preferredTimeKey)
    }

    private func scheduleDailyReminder(hour: Int = 8, minute: Int = 0, persistTime: Bool = true) async {
        if persistTime {
            reminderHour = hour
            reminderMinute = minute
        }

        let content = UNMutableNotificationContent()
        content.title = L("notif.title")
        content.body = L("notif.body")
        content.sound = .default
        content.userInfo = [Self.deepLinkUserInfoKey: YogaDeepLink.startToday.url.absoluteString]

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: dailyReminderID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [dailyReminderID])
        guard !Task.isCancelled else { return }
        do {
            try await center.add(request)
        } catch {
            #if DEBUG
            print("Error scheduling daily notification: \(error.localizedDescription)")
            #endif
        }
    }

    func cancelDailyReminder() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [dailyReminderID])
    }

    /// Schedules a one-off evening reminder so the user doesn't break a streak.
    private func scheduleStreakProtection(streakDays: Int) async {
        guard let fireDate = Self.streakFireDate(
            now: Date(),
            nudgeHour: streakNudgeHour,
            nudgeMinute: streakNudgeMinute
        ) else {
            cancelStreakProtection()
            return
        }

        let content = UNMutableNotificationContent()
        content.title = L("streak.notif.title")
        content.body = L("streak.notif.body", streakDays)
        content.sound = .default
        content.userInfo = [Self.deepLinkUserInfoKey: YogaDeepLink.startToday.url.absoluteString]

        let triggerComps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
        let request = UNNotificationRequest(identifier: streakProtectionID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [streakProtectionID])
        guard !Task.isCancelled else { return }
        do {
            try await center.add(request)
        } catch {
            #if DEBUG
            print("Error scheduling streak notification: \(error.localizedDescription)")
            #endif
        }
    }

    private func cancelStreakProtection() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [streakProtectionID])
    }
}

// MARK: - Pure Helpers

extension NotificationManager {
    nonisolated static func isAuthorizedStatus(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    nonisolated static func preferredDefaultHour(for preferredTimeKey: String?) -> Int {
        switch preferredTimeKey {
        case "onb.time.afternoon":
            return 13
        case "onb.time.evening":
            return 19
        default:
            return 8
        }
    }

    nonisolated static func habitualHour(
        from sessions: [SessionRecord],
        preferredTimeKey: String? = nil,
        calendar: Calendar = .current
    ) -> Int {
        guard !sessions.isEmpty else {
            return preferredDefaultHour(for: preferredTimeKey)
        }
        var counts: [Int: Int] = [:]
        for session in sessions.suffix(60) {
            let hour = calendar.component(.hour, from: session.date)
            counts[hour, default: 0] += 1
        }
        let best = counts.max { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value < rhs.value }
            return lhs.key > rhs.key
        }
        return best?.key ?? preferredDefaultHour(for: preferredTimeKey)
    }

    nonisolated static func streakFireDate(
        now: Date,
        nudgeHour: Int = 20,
        nudgeMinute: Int = 30,
        minimumLeadMinutes: Int = 15,
        calendar: Calendar = .current
    ) -> Date? {
        var comps = calendar.dateComponents([.year, .month, .day], from: now)
        comps.hour = nudgeHour
        comps.minute = nudgeMinute
        comps.second = 0
        guard let fireDate = calendar.date(from: comps) else { return nil }
        guard fireDate.timeIntervalSince(now) >= Double(minimumLeadMinutes * 60) else { return nil }
        return fireDate
    }

    nonisolated static func deepLink(from userInfo: [AnyHashable: Any]) -> YogaDeepLink? {
        guard let rawURL = userInfo[deepLinkUserInfoKey] as? String,
              let url = URL(string: rawURL) else {
            return nil
        }
        return YogaDeepLink.parse(url)
    }
}
