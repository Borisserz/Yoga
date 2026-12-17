import SwiftData
import XCTest
@testable import Yoga1

final class LocalizationPluralizationTests: XCTestCase {

    private func russianBundle() throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "ru", ofType: "lproj"))
        return try XCTUnwrap(Bundle(path: path))
    }

    private func englishBundle() throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        return try XCTUnwrap(Bundle(path: path))
    }

    private func formatLocalized(_ key: String, _ count: Int, bundle: Bundle, locale: Locale) -> String {
        let format = NSLocalizedString(key, tableName: nil, bundle: bundle, value: "", comment: "")
        return String(format: format, locale: locale, arguments: [count])
    }

    func testRussianPluralizationResolvesZeroOneFewMany() throws {
        let ruBundle = try russianBundle()
        let ruLocale = Locale(identifier: "ru")

        let expected: [(String, [(Int, String)])] = [
            ("%lld poses", [(0, "0 поз"), (1, "1 поза"), (2, "2 позы"), (5, "5 поз"), (21, "21 поза")]),
            ("%lld minutes", [(0, "0 минут"), (1, "1 минута"), (3, "3 минуты"), (11, "11 минут")]),
            ("%lld Minutes", [(0, "0 минут"), (1, "1 минута"), (3, "3 минуты"), (11, "11 минут")]),
            ("%lld days", [(0, "0 дней"), (1, "1 день"), (4, "4 дня"), (7, "7 дней")]),
            ("%lld-Day Streak", [(0, "Серия: 0 дней"), (1, "Серия: 1 день"), (2, "Серия: 2 дня"), (5, "Серия: 5 дней")]),
            ("%lld Day Streak", [(0, "Серия: 0 дней"), (1, "Серия: 1 день"), (2, "Серия: 2 дня"), (5, "Серия: 5 дней")]),
            ("%lld steps", [(0, "0 шагов"), (1, "1 шаг"), (3, "3 шага"), (8, "8 шагов")]),
            ("%lld Steps", [(0, "0 этапов"), (1, "1 этап"), (3, "3 этапа"), (8, "8 этапов")]),
            ("%lld Rounds", [(0, "0 раундов"), (1, "1 раунд"), (2, "2 раунда"), (6, "6 раундов")])
        ]

        for (key, cases) in expected {
            for (count, want) in cases {
                XCTAssertEqual(
                    formatLocalized(key, count, bundle: ruBundle, locale: ruLocale),
                    want,
                    "RU plural mismatch for \(key) count=\(count)"
                )
            }
        }
    }

    func testEnglishPluralizationResolvesZeroOneOther() throws {
        let enBundle = try englishBundle()
        let enLocale = Locale(identifier: "en")

        let expected: [(String, [(Int, String)])] = [
            ("%lld poses", [(0, "0 poses"), (1, "1 pose"), (5, "5 poses")]),
            ("%lld minutes", [(0, "0 minutes"), (1, "1 minute"), (10, "10 minutes")]),
            ("%lld Minutes", [(0, "0 Minutes"), (1, "1 Minute"), (10, "10 Minutes")]),
            ("%lld days", [(0, "0 days"), (1, "1 day"), (7, "7 days")]),
            ("%lld-Day Streak", [(0, "0-Day Streak"), (1, "1-Day Streak"), (5, "5-Day Streak")]),
            ("%lld Day Streak", [(0, "0 Day Streak"), (1, "1 Day Streak"), (5, "5 Day Streak")]),
            ("%lld steps", [(0, "0 steps"), (1, "1 step"), (4, "4 steps")]),
            ("%lld Steps", [(0, "0 Steps"), (1, "1 Step"), (4, "4 Steps")]),
            ("%lld Rounds", [(0, "0 Rounds"), (1, "1 Round"), (4, "4 Rounds")])
        ]

        for (key, cases) in expected {
            for (count, want) in cases {
                XCTAssertEqual(
                    formatLocalized(key, count, bundle: enBundle, locale: enLocale),
                    want,
                    "EN plural mismatch for \(key) count=\(count)"
                )
            }
        }
    }

    func testHelperLResolvesPluralKeyWithoutRawFormatTokens() {
        let single = L("%lld poses", 1)
        let multiple = L("%lld poses", 5)
        XCTAssertFalse(single.contains("%lld"))
        XCTAssertFalse(single.contains("%#@"))
        XCTAssertFalse(multiple.contains("%lld"))
        XCTAssertFalse(multiple.contains("%#@"))
    }

    func testWave6AndMilestoneStringsExistInBothEnglishAndRussianBundles() throws {
        let enBundle = try englishBundle()
        let ruBundle = try russianBundle()

        let keys = [
            "Your Saved Flows",
            "+%lld XP",
            "Pose Complete",
            "Stage Evolved!",
            "First Step",
            "Start your first yoga session",
            "7-Day Streak",
            "Practice 7 days in a row",
            "30-Day Streak",
            "Practice 30 days in a row",
            "No poses in this flow",
            "This practice has no poses available right now."
        ]
        for key in keys {
            let en = NSLocalizedString(key, tableName: nil, bundle: enBundle, value: "__MISSING__", comment: "")
            let ru = NSLocalizedString(key, tableName: nil, bundle: ruBundle, value: "__MISSING__", comment: "")
            XCTAssertNotEqual(en, "__MISSING__", "Missing EN for \(key)")
            XCTAssertNotEqual(ru, "__MISSING__", "Missing RU for \(key)")
            XCTAssertFalse(en.isEmpty)
            XCTAssertFalse(ru.isEmpty)
        }
    }

    @MainActor
    func testSavedFlowQuickResumeConversionProducesIdentifiableDailyPlan() throws {
        let schema = Schema([CustomFlowModel.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        let context = container.mainContext

        let flow = CustomFlowModel(
            title: "Morning Mobility",
            poseKeys: ["cat_cow", "downward_dog", "balasana"],
            breathKey: "breath.box",
            totalMinutes: 12,
            isAIGenerated: false
        )
        context.insert(flow)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<CustomFlowModel>())
        XCTAssertEqual(fetched.count, 1)

        let plan1 = GeneratedFlowPlan.fromSwiftDataModel(fetched[0]).toDailyPlan()
        let plan2 = GeneratedFlowPlan.fromSwiftDataModel(fetched[0]).toDailyPlan()

        XCTAssertEqual(plan1.title, "Morning Mobility")
        XCTAssertEqual(plan1.totalMinutes, 12)
        XCTAssertEqual(plan1.poses.map(\.key), ["cat_cow", "downward_dog", "balasana"])
        XCTAssertNotEqual(plan1.id, plan2.id)
    }

    func testWaveAFixedRussianPluralizations() throws {
        let ruBundle = try russianBundle()
        let ruLocale = Locale(identifier: "ru")

        let durationFmt = NSLocalizedString("Duration: %lld minutes", tableName: nil, bundle: ruBundle, value: "", comment: "")
        XCTAssertEqual(String(format: durationFmt, locale: ruLocale, 1), "Длительность: 1 минута")
        XCTAssertEqual(String(format: durationFmt, locale: ruLocale, 2), "Длительность: 2 минуты")
        XCTAssertEqual(String(format: durationFmt, locale: ruLocale, 5), "Длительность: 5 минут")

        let adaptiveFmt = NSLocalizedString("course.adaptive.desc", tableName: nil, bundle: ruBundle, value: "", comment: "")
        XCTAssertEqual(String(format: adaptiveFmt, locale: ruLocale, 1), "Персональный план на 1 день под вашу цель.")
        XCTAssertEqual(String(format: adaptiveFmt, locale: ruLocale, 3), "Персональный план на 3 дня под вашу цель.")
        XCTAssertEqual(String(format: adaptiveFmt, locale: ruLocale, 7), "Персональный план на 7 дней под вашу цель.")

        let completedFmt = NSLocalizedString("Completed: %lld of %lld days", tableName: nil, bundle: ruBundle, value: "", comment: "")
        XCTAssertEqual(String(format: completedFmt, locale: ruLocale, 1, 1), "Пройдено: 1 из 1 дня")
        XCTAssertEqual(String(format: completedFmt, locale: ruLocale, 2, 7), "Пройдено: 2 из 7 дней")

        let levelArcFmt = NSLocalizedString("Level %lld %@ arc of %lld poses focusing on %@.", tableName: nil, bundle: ruBundle, value: "", comment: "")
        XCTAssertEqual(
            String(format: levelArcFmt, locale: ruLocale, 1, "Утро", 1, "Спина"),
            "Последовательность уровня 1 (Утро) из 1 позы с фокусом: Спина."
        )
        XCTAssertEqual(
            String(format: levelArcFmt, locale: ruLocale, 2, "Сила", 5, "Кор"),
            "Последовательность уровня 2 (Сила) из 5 поз с фокусом: Кор."
        )

        let savedFlowFmt = NSLocalizedString("Saved %lld-minute flow featuring %lld structured poses.", tableName: nil, bundle: ruBundle, value: "", comment: "")
        XCTAssertEqual(
            String(format: savedFlowFmt, locale: ruLocale, 10, 1),
            "Сохранённая 10-минутная практика из 1 структурированной позы."
        )
        XCTAssertEqual(
            String(format: savedFlowFmt, locale: ruLocale, 15, 5),
            "Сохранённая 15-минутная практика из 5 структурированных поз."
        )
    }

    func testWaveAStringsExistInBothEnglishAndRussianBundles() throws {
        let enBundle = try englishBundle()
        let ruBundle = try russianBundle()

        let keys = [
            "BEGINNER",
            "Intermediate",
            "Loading leaderboard",
            "Offline: showing only your standings",
            "Sessions Done",
            "Yoga Workouts",
            "Relaxation Space",
            "Cloud AI Privacy",
            "Sent to DeepSeek via Firebase",
            "Open Settings",
            "error.network.check_connection",
            "ai.quota_limit_notice"
        ]

        for key in keys {
            let en = NSLocalizedString(key, tableName: nil, bundle: enBundle, value: "__MISSING__", comment: "")
            let ru = NSLocalizedString(key, tableName: nil, bundle: ruBundle, value: "__MISSING__", comment: "")
            XCTAssertNotEqual(en, "__MISSING__", "Missing EN translation for '\(key)'")
            XCTAssertNotEqual(ru, "__MISSING__", "Missing RU translation for '\(key)'")
            XCTAssertFalse(en.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(ru.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
