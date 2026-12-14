import SwiftData
import XCTest
@testable import Yoga1

final class ProgramCourseCatalogTests: XCTestCase {

    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([YogaCourse.self, CourseDay.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    @MainActor
    func testGenerateDefaultCoursesSeedsAdaptiveAndThreePredefinedCourses() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
            courses: [],
            goalKey: "onb.goal.strength",
            levelKey: "onb.level.intermediate",
            context: context
        )

        let courses = try context.fetch(FetchDescriptor<YogaCourse>())
        XCTAssertEqual(courses.count, 4)

        let adaptive = try XCTUnwrap(courses.first { $0.title == "course.adaptive.title.strength" })
        XCTAssertEqual(adaptive.level, 2)
        XCTAssertEqual(adaptive.days.count, 30)

        let flexibility = try XCTUnwrap(courses.first { $0.title == "program.flexibility.title" })
        let strength = try XCTUnwrap(courses.first { $0.title == "program.strength.title" })
        let calm = try XCTUnwrap(courses.first { $0.title == "program.calm.title" })
        XCTAssertEqual(flexibility.days.count, 14)
        XCTAssertEqual(strength.days.count, 14)
        XCTAssertEqual(calm.days.count, 14)
    }

    @MainActor
    func testMigrateLegacyTitlesMapsOldTitlesAndDescriptions() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let legacyCourse = YogaCourse(title: "Flexibility Journey", desc: "Old description", level: 1)
        let adaptiveLegacy = YogaCourse(title: "Calm & Restore", desc: "Old adaptive description", level: 1)
        context.insert(legacyCourse)
        context.insert(adaptiveLegacy)
        try context.save()

        ProgramCourseCatalog.migrateLegacyTitlesIfNeeded(courses: [legacyCourse, adaptiveLegacy], context: context)

        XCTAssertEqual(legacyCourse.title, "program.flexibility.title")
        XCTAssertEqual(legacyCourse.desc, "program.flexibility.desc")
        XCTAssertEqual(adaptiveLegacy.title, "course.adaptive.title.calm")
        XCTAssertEqual(adaptiveLegacy.desc, "course.adaptive.desc")
    }

    @MainActor
    func testLocalizedLabelsCoversAndDifficultyHelpers() {
        let adaptive = YogaCourse(title: "course.adaptive.title.flexibility", desc: "course.adaptive.desc", level: 1)
        adaptive.days = [CourseDay(dayNumber: 1, poseName: "tadasana", durationMinutes: 10)]

        XCTAssertFalse(ProgramCourseCatalog.localizedTitle(for: adaptive).isEmpty)
        XCTAssertFalse(ProgramCourseCatalog.localizedDesc(for: adaptive).isEmpty)
        XCTAssertNotNil(ProgramCourseCatalog.coverImage(for: adaptive))

        XCTAssertEqual(ProgramCourseCatalog.difficultyLabel(1), "BEGINNER")
        XCTAssertEqual(ProgramCourseCatalog.difficultyLabel(2), "INTERMEDIATE")
        XCTAssertEqual(ProgramCourseCatalog.difficultyLabel(3), "ADVANCED")
    }
}
