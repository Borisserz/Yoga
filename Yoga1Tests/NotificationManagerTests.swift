import XCTest
@testable import Yoga1

final class NotificationManagerTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.NotificationTests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        if let suiteName {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
    }

    // MARK: - Preferences & Reset

    @MainActor
    func testPreferencesDefaultValuesSaveAndClear() {
        let manager = NotificationManager(defaults: defaults)

        XCTAssertTrue(manager.isDailyReminderEnabled)
        XCTAssertTrue(manager.isStreakProtectionEnabled)
        XCTAssertEqual(manager.reminderHour, 8)
        XCTAssertEqual(manager.reminderMinute, 0)
        XCTAssertFalse(manager.hasSavedReminderTime)

        manager.savePreferences(dailyEnabled: false, streakEnabled: false, hour: 19, minute: 45)

        XCTAssertFalse(manager.isDailyReminderEnabled)
        XCTAssertFalse(manager.isStreakProtectionEnabled)
        XCTAssertEqual(manager.reminderHour, 19)
        XCTAssertEqual(manager.reminderMinute, 45)
        XCTAssertTrue(manager.hasSavedReminderTime)

        let reloaded = NotificationManager(defaults: defaults)
        XCTAssertFalse(reloaded.isDailyReminderEnabled)
        XCTAssertFalse(reloaded.isStreakProtectionEnabled)
        XCTAssertEqual(reloaded.reminderHour, 19)
        XCTAssertEqual(reloaded.reminderMinute, 45)
        XCTAssertTrue(reloaded.hasSavedReminderTime)

        reloaded.clearYogaNotifications()

        XCTAssertTrue(reloaded.isDailyReminderEnabled)
        XCTAssertTrue(reloaded.isStreakProtectionEnabled)
        XCTAssertEqual(reloaded.reminderHour, 8)
        XCTAssertEqual(reloaded.reminderMinute, 0)
        XCTAssertFalse(reloaded.hasSavedReminderTime)
    }

    // MARK: - Preferred Default & Habitual Hour

    func testPreferredDefaultHourMapping() {
        XCTAssertEqual(NotificationManager.preferredDefaultHour(for: "onb.time.morning"), 8)
        XCTAssertEqual(NotificationManager.preferredDefaultHour(for: "onb.time.afternoon"), 13)
        XCTAssertEqual(NotificationManager.preferredDefaultHour(for: "onb.time.evening"), 19)
        XCTAssertEqual(NotificationManager.preferredDefaultHour(for: "onb.time.unknown"), 8)
        XCTAssertEqual(NotificationManager.preferredDefaultHour(for: nil), 8)
    }

    func testHabitualHourFallsBackToPreferredTimeWhenEmpty() {
        XCTAssertEqual(
            NotificationManager.habitualHour(from: [], preferredTimeKey: "onb.time.morning"),
            8
        )
        XCTAssertEqual(
            NotificationManager.habitualHour(from: [], preferredTimeKey: "onb.time.afternoon"),
            13
        )
        XCTAssertEqual(
            NotificationManager.habitualHour(from: [], preferredTimeKey: "onb.time.evening"),
            19
        )
    }

    @MainActor
    func testHabitualHourSelectsMostFrequentAndBreaksTiesDeterministically() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))

        func makeDate(hour: Int, dayOffset: Int = 0) throws -> Date {
            let comps = DateComponents(year: 2026, month: 6, day: 10 + dayOffset, hour: hour, minute: 15)
            return try XCTUnwrap(calendar.date(from: comps))
        }

        let sessions = try [
            SessionRecord(date: makeDate(hour: 18), durationMinutes: 10),
            SessionRecord(date: makeDate(hour: 18, dayOffset: 1), durationMinutes: 10),
            SessionRecord(date: makeDate(hour: 7), durationMinutes: 10)
        ]
        XCTAssertEqual(
            NotificationManager.habitualHour(from: sessions, preferredTimeKey: "onb.time.morning", calendar: calendar),
            18
        )

        // Tie between 7:00 and 19:00 (2 each) should pick smaller hour (7) deterministically.
        let tiedSessions = try [
            SessionRecord(date: makeDate(hour: 19), durationMinutes: 10),
            SessionRecord(date: makeDate(hour: 7), durationMinutes: 10),
            SessionRecord(date: makeDate(hour: 19, dayOffset: 1), durationMinutes: 10),
            SessionRecord(date: makeDate(hour: 7, dayOffset: 1), durationMinutes: 10)
        ]
        XCTAssertEqual(
            NotificationManager.habitualHour(from: tiedSessions, calendar: calendar),
            7
        )
    }

    // MARK: - Streak Fire Date

    func testStreakFireDateHonorsLeadWindowAndCutoff() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))

        func makeDate(hour: Int, minute: Int) throws -> Date {
            let comps = DateComponents(year: 2026, month: 6, day: 15, hour: hour, minute: minute, second: 0)
            return try XCTUnwrap(calendar.date(from: comps))
        }

        let at1800 = try makeDate(hour: 18, minute: 0)
        let expected2030 = try makeDate(hour: 20, minute: 30)
        XCTAssertEqual(
            NotificationManager.streakFireDate(now: at1800, calendar: calendar),
            expected2030
        )

        let at2020 = try makeDate(hour: 20, minute: 20)
        XCTAssertNil(NotificationManager.streakFireDate(now: at2020, calendar: calendar))

        let at2200 = try makeDate(hour: 22, minute: 0)
        XCTAssertNil(NotificationManager.streakFireDate(now: at2200, calendar: calendar))

        let at2355 = try makeDate(hour: 23, minute: 55)
        XCTAssertNil(NotificationManager.streakFireDate(now: at2355, calendar: calendar))
    }

    // MARK: - Deep Link Parsing

    func testDeepLinkParsingFromNotificationUserInfo() {
        let validPayload: [AnyHashable: Any] = [
            NotificationManager.deepLinkUserInfoKey: YogaDeepLink.startToday.url.absoluteString
        ]
        XCTAssertEqual(NotificationManager.deepLink(from: validPayload), .startToday)

        XCTAssertNil(NotificationManager.deepLink(from: [:]))
        XCTAssertNil(NotificationManager.deepLink(from: [NotificationManager.deepLinkUserInfoKey: 42]))
        XCTAssertNil(NotificationManager.deepLink(from: [NotificationManager.deepLinkUserInfoKey: "https://example.com"]))
        XCTAssertNil(NotificationManager.deepLink(from: [NotificationManager.deepLinkUserInfoKey: "yoga1://unknown"]))
    }
}
