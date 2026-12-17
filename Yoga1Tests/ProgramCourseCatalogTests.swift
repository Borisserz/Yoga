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
    func testGenerateDefaultCoursesSeedsAdaptiveAndNinePredefinedCourses() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
            courses: [],
            goalKey: "onb.goal.strength",
            levelKey: "onb.level.intermediate",
            context: context
        )

        let courses = try context.fetch(FetchDescriptor<YogaCourse>())
        XCTAssertEqual(courses.count, 10)

        let adaptive = try XCTUnwrap(courses.first { $0.title == "course.adaptive.title.strength" })
        XCTAssertEqual(adaptive.level, 2)
        XCTAssertEqual(adaptive.days.count, 30)

        let expectedDayCounts: [String: Int] = [
            "program.flexibility.title": 14,
            "program.strength.title": 14,
            "program.calm.title": 14,
            "program.morning.title": 7,
            "program.desk_spine.title": 10,
            "program.deep_sleep.title": 7,
            "program.hip_unlock.title": 14,
            "program.core_balance.title": 14,
            "program.stress_detox.title": 7
        ]

        for (titleKey, expectedDays) in expectedDayCounts {
            let course = try XCTUnwrap(courses.first { $0.title == titleKey }, "Missing program \(titleKey)")
            XCTAssertEqual(course.days.count, expectedDays, "Unexpected day count for \(titleKey)")
            XCTAssertFalse(ProgramCourseCatalog.localizedTitle(for: course).isEmpty)
            XCTAssertFalse(ProgramCourseCatalog.localizedDesc(for: course).isEmpty)
            XCTAssertNotNil(ProgramCourseCatalog.coverImage(for: course), "Missing cover for \(titleKey)")
        }

        // Calling again idempotently adds missing tracks only and keeps existing rows untouched.
        ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
            courses: courses,
            goalKey: "onb.goal.calm",
            levelKey: "onb.level.beginner",
            context: context
        )
        let refetched = try context.fetch(FetchDescriptor<YogaCourse>())
        XCTAssertEqual(refetched.count, 10)
    }

    @MainActor
    func testGenerateDefaultCoursesUpgradesLegacy4CourseDatabaseIdempotently() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let existingAdaptive = YogaCourse(title: "course.adaptive.title.calm", desc: "course.adaptive.desc", level: 1)
        let existingFlexibility = YogaCourse(title: "program.flexibility.title", desc: "program.flexibility.desc", level: 1)
        let existingStrength = YogaCourse(title: "program.strength.title", desc: "program.strength.desc", level: 2)
        let existingCalm = YogaCourse(title: "program.calm.title", desc: "program.calm.desc", level: 1)
        existingCalm.days = [CourseDay(dayNumber: 1, isCompleted: true, poseName: "balasana", durationMinutes: 12)]
        [existingAdaptive, existingFlexibility, existingStrength, existingCalm].forEach { context.insert($0) }
        try context.save()

        let existing = try context.fetch(FetchDescriptor<YogaCourse>())
        ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
            courses: existing,
            goalKey: "onb.goal.flexibility",
            levelKey: "onb.level.beginner",
            context: context
        )

        let upgraded = try context.fetch(FetchDescriptor<YogaCourse>())
        XCTAssertEqual(upgraded.count, 10)
        let preservedCalm = try XCTUnwrap(upgraded.first { $0.title == "program.calm.title" })
        XCTAssertEqual(preservedCalm.days.count, 1)
        XCTAssertTrue(preservedCalm.days.first?.isCompleted == true)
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

    @MainActor
    func testCourseSessionPlannerRespectsLevelAndArcForDeepSleep() throws {
        let day = CourseDay(dayNumber: 1, isCompleted: false, poseName: "legs_up_wall", durationMinutes: 10)
        let plan = CourseSessionPlanner.buildPlan(
            for: day,
            courseTitleKey: "program.deep_sleep.title",
            courseLevel: 1
        )

        XCTAssertGreaterThanOrEqual(plan.poses.count, 5)
        XCTAssertTrue(plan.poses.allSatisfy { $0.level <= 1 })
        XCTAssertTrue(plan.poses.contains { $0.key == "legs_up_wall" })
        XCTAssertNotNil(plan.breath)

        let phases = plan.poses.map(\.arcPhase)
        if let lastWarmup = phases.lastIndex(of: .warmup), let firstCooldown = phases.firstIndex(of: .cooldown) {
            XCTAssertLessThan(lastWarmup, firstCooldown)
        }
        let lastKey = try XCTUnwrap(plan.poses.last?.key)
        XCTAssertTrue(["corpse", "legs_up_wall", "balasana", "happy_baby"].contains(lastKey))
    }

    @MainActor
    func testCourseSessionPlannerIncludesFocusPoseAndBreathForStrength() {
        let day = CourseDay(dayNumber: 3, isCompleted: false, poseName: "plank", durationMinutes: 12)
        let plan = CourseSessionPlanner.buildPlan(
            for: day,
            courseTitleKey: "program.strength.title",
            courseLevel: 2
        )

        XCTAssertTrue(plan.poses.allSatisfy { $0.level <= 2 })
        XCTAssertTrue(plan.poses.contains { $0.key == "plank" })
        XCTAssertNotNil(plan.breath)
    }
}
