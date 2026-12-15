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

    func testRussianPluralizationResolvesOneFewMany() throws {
        let ruBundle = try russianBundle()
        let ruLocale = Locale(identifier: "ru")

        XCTAssertEqual(formatLocalized("%lld poses", 1, bundle: ruBundle, locale: ruLocale), "1 поза")
        XCTAssertEqual(formatLocalized("%lld poses", 2, bundle: ruBundle, locale: ruLocale), "2 позы")
        XCTAssertEqual(formatLocalized("%lld poses", 5, bundle: ruBundle, locale: ruLocale), "5 поз")
        XCTAssertEqual(formatLocalized("%lld poses", 21, bundle: ruBundle, locale: ruLocale), "21 поза")

        XCTAssertEqual(formatLocalized("%lld minutes", 1, bundle: ruBundle, locale: ruLocale), "1 минута")
        XCTAssertEqual(formatLocalized("%lld minutes", 3, bundle: ruBundle, locale: ruLocale), "3 минуты")
        XCTAssertEqual(formatLocalized("%lld minutes", 11, bundle: ruBundle, locale: ruLocale), "11 минут")

        XCTAssertEqual(formatLocalized("%lld days", 1, bundle: ruBundle, locale: ruLocale), "1 день")
        XCTAssertEqual(formatLocalized("%lld days", 4, bundle: ruBundle, locale: ruLocale), "4 дня")
        XCTAssertEqual(formatLocalized("%lld days", 7, bundle: ruBundle, locale: ruLocale), "7 дней")

        XCTAssertEqual(formatLocalized("%lld-Day Streak", 1, bundle: ruBundle, locale: ruLocale), "Серия: 1 день")
        XCTAssertEqual(formatLocalized("%lld-Day Streak", 2, bundle: ruBundle, locale: ruLocale), "Серия: 2 дня")
        XCTAssertEqual(formatLocalized("%lld-Day Streak", 5, bundle: ruBundle, locale: ruLocale), "Серия: 5 дней")

        XCTAssertEqual(formatLocalized("%lld Day Streak", 1, bundle: ruBundle, locale: ruLocale), "Серия: 1 день")
        XCTAssertEqual(formatLocalized("%lld Day Streak", 2, bundle: ruBundle, locale: ruLocale), "Серия: 2 дня")
        XCTAssertEqual(formatLocalized("%lld Day Streak", 5, bundle: ruBundle, locale: ruLocale), "Серия: 5 дней")

        XCTAssertEqual(formatLocalized("%lld steps", 1, bundle: ruBundle, locale: ruLocale), "1 шаг")
        XCTAssertEqual(formatLocalized("%lld steps", 3, bundle: ruBundle, locale: ruLocale), "3 шага")
        XCTAssertEqual(formatLocalized("%lld steps", 8, bundle: ruBundle, locale: ruLocale), "8 шагов")

        XCTAssertEqual(formatLocalized("%lld Rounds", 1, bundle: ruBundle, locale: ruLocale), "1 раунд")
        XCTAssertEqual(formatLocalized("%lld Rounds", 2, bundle: ruBundle, locale: ruLocale), "2 раунда")
        XCTAssertEqual(formatLocalized("%lld Rounds", 6, bundle: ruBundle, locale: ruLocale), "6 раундов")
    }

    func testEnglishPluralizationResolvesOneOther() throws {
        let enBundle = try englishBundle()
        let enLocale = Locale(identifier: "en")

        XCTAssertEqual(formatLocalized("%lld poses", 1, bundle: enBundle, locale: enLocale), "1 pose")
        XCTAssertEqual(formatLocalized("%lld poses", 5, bundle: enBundle, locale: enLocale), "5 poses")
        XCTAssertEqual(formatLocalized("%lld minutes", 1, bundle: enBundle, locale: enLocale), "1 minute")
        XCTAssertEqual(formatLocalized("%lld minutes", 10, bundle: enBundle, locale: enLocale), "10 minutes")
        XCTAssertEqual(formatLocalized("%lld Rounds", 1, bundle: enBundle, locale: enLocale), "1 Round")
        XCTAssertEqual(formatLocalized("%lld Rounds", 4, bundle: enBundle, locale: enLocale), "4 Rounds")
    }

    func testHelperLResolvesPluralKeyWithoutRawFormatTokens() {
        let single = L("%lld poses", 1)
        let multiple = L("%lld poses", 5)
        XCTAssertFalse(single.contains("%lld"))
        XCTAssertFalse(single.contains("%#@"))
        XCTAssertFalse(multiple.contains("%lld"))
        XCTAssertFalse(multiple.contains("%#@"))
    }

    func testWave6StringsExistInBothEnglishAndRussianBundles() throws {
        let enBundle = try englishBundle()
        let ruBundle = try russianBundle()

        let keys = ["Your Saved Flows", "+%lld XP", "Pose Complete", "Stage Evolved!"]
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
}
