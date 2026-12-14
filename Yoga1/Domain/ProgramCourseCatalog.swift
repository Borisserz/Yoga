import Foundation
import SwiftData
internal import SwiftUI

@MainActor
enum ProgramCourseCatalog {
    private static let fallbackCopy: [String: (title: String, desc: String)] = [
        "program.flexibility.title": ("Flexibility Journey", "Gentle mobility and lengthening over 14 days."),
        "program.strength.title": ("Core Strength Builder", "Standing and core-focused strength over 14 days."),
        "program.calm.title": ("Calm & Restoration", "Restorative poses to settle the nervous system."),
        "course.adaptive.title.flexibility": ("Adaptive Flexibility", "Personalized daily sessions for mobility."),
        "course.adaptive.title.strength": ("Adaptive Strength", "Personalized daily sessions for strength."),
        "course.adaptive.title.calm": ("Adaptive Calm", "Personalized daily sessions for restoration."),
        "Flexibility Journey": ("Flexibility Journey", "Gentle mobility and lengthening over 14 days."),
        "Core Strength Builder": ("Core Strength Builder", "Standing and core-focused strength over 14 days."),
        "Calm & Restoration": ("Calm & Restoration", "Restorative poses to settle the nervous system.")
    ]

    static func migrateLegacyTitlesIfNeeded(courses: [YogaCourse], context: ModelContext) {
        let legacy: [String: (title: String, desc: String)] = [
            "Flexibility Journey": ("program.flexibility.title", "program.flexibility.desc"),
            "Core Strength Builder": ("program.strength.title", "program.strength.desc"),
            "Calm & Restoration": ("program.calm.title", "program.calm.desc"),
            "Adaptive Flexibility": ("course.adaptive.title.flexibility", "course.adaptive.desc"),
            "Adaptive Strength": ("course.adaptive.title.strength", "course.adaptive.desc"),
            "Adaptive Calm": ("course.adaptive.title.calm", "course.adaptive.desc"),
            "Calm & Restore": ("course.adaptive.title.calm", "course.adaptive.desc"),
            "Strength Builder": ("course.adaptive.title.strength", "course.adaptive.desc")
        ]
        var changed = false
        for course in courses {
            if let mapped = legacy[course.title] {
                course.title = mapped.title
                course.desc = mapped.desc
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    static func generateDefaultCoursesIfNeeded(courses: [YogaCourse], goalKey: String, levelKey: String, context: ModelContext) {
        guard courses.count < 4 else { return }
        generateAdaptiveCourse(courses: courses, goalKey: goalKey, levelKey: levelKey, context: context)
        generatePredefinedCourse(
            courses: courses,
            spec: PredefinedCourseSpec(
                title: "program.flexibility.title",
                desc: "program.flexibility.desc",
                level: 1,
                poses: ["cat_cow", "downward_dog", "cobra", "seated_forward_bend", "seated_twist", "triangle", "pigeon"]
            ),
            context: context
        )
        generatePredefinedCourse(
            courses: courses,
            spec: PredefinedCourseSpec(
                title: "program.strength.title",
                desc: "program.strength.desc",
                level: 2,
                poses: ["warrior_i", "warrior_ii", "utkatasana", "plank", "boat", "half_moon", "bakasana"]
            ),
            context: context
        )
        generatePredefinedCourse(
            courses: courses,
            spec: PredefinedCourseSpec(
                title: "program.calm.title",
                desc: "program.calm.desc",
                level: 1,
                poses: ["balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend"]
            ),
            context: context
        )
    }

    private struct PredefinedCourseSpec {
        let title: String
        let desc: String
        let level: Int
        let poses: [String]
    }

    private static func generateAdaptiveCourse(courses: [YogaCourse], goalKey: String, levelKey: String, context: ModelContext) {
        let adaptiveTitleKey = titleKey(for: goalKey)
        if courses.contains(where: { $0.title == adaptiveTitleKey }) { return }
        let level = experienceLevel(for: levelKey)
        let pool = posePool(for: goalKey, level: level)
        let course = YogaCourse(title: adaptiveTitleKey, desc: "course.adaptive.desc", level: level)
        context.insert(course)
        for dayIndex in 1...30 {
            let day = CourseDay(dayNumber: dayIndex, isCompleted: false, poseName: pool[(dayIndex - 1) % pool.count], durationMinutes: 8 + (dayIndex / 4))
            context.insert(day)
            course.days.append(day)
        }
        try? context.save()
    }

    private static func generatePredefinedCourse(courses: [YogaCourse], spec: PredefinedCourseSpec, context: ModelContext) {
        if courses.contains(where: { $0.title == spec.title }) { return }
        let course = YogaCourse(title: spec.title, desc: spec.desc, level: spec.level)
        context.insert(course)
        for dayIndex in 1...14 {
            let day = CourseDay(
                dayNumber: dayIndex,
                isCompleted: false,
                poseName: spec.poses[(dayIndex - 1) % spec.poses.count],
                durationMinutes: 10 + (dayIndex / 3)
            )
            context.insert(day)
            course.days.append(day)
        }
        try? context.save()
    }

    static func localizedTitle(for course: YogaCourse) -> String {
        let resolved = L(course.title)
        return resolved != course.title ? resolved : (fallbackCopy[course.title]?.title ?? course.title)
    }

    static func localizedDesc(for course: YogaCourse) -> String {
        if course.desc == "course.adaptive.desc" {
            let format = L(course.desc, course.days.count)
            return format != course.desc ? format : "A \(course.days.count)-day path tailored to your goal and level."
        }
        let resolved = L(course.desc)
        return resolved != course.desc ? resolved : (fallbackCopy[course.title]?.desc ?? course.desc)
    }

    static func coverImage(for course: YogaCourse) -> UIImage? {
        let key = course.title.lowercased()
        if key.contains("adaptive") { return UIImage(named: "program_adaptive") }
        if key.contains("flexibility") { return UIImage(named: "program_flexibility") }
        if key.contains("strength") { return UIImage(named: "program_strength") ?? UIImage(named: "category_strength") }
        return UIImage(named: "program_calm") ?? UIImage(named: "category_restorative")
    }

    static func paletteFor(_ course: YogaCourse, palette: SanctuaryPalette) -> [Color] {
        let key = course.title.lowercased()
        if key.contains("flexibility") { return [.orange, .pink] }
        if key.contains("strength") { return [.red, .purple] }
        if key.contains("calm") { return [.indigo, .cyan] }
        return [palette.primaryAccent, palette.secondaryAccent]
    }

    static func iconFor(_ course: YogaCourse) -> String {
        let key = course.title.lowercased()
        if key.contains("flexibility") { return "figure.cooldown" }
        if key.contains("strength") { return "bolt.heart.fill" }
        if key.contains("calm") { return "heart.fill" }
        return "sparkles"
    }

    static func difficultyLabel(_ level: Int) -> String {
        switch level {
        case 3: return "ADVANCED"
        case 2: return "INTERMEDIATE"
        default: return "BEGINNER"
        }
    }

    static func difficultyColor(_ level: Int, palette: SanctuaryPalette) -> Color {
        switch level {
        case 3: return .red
        case 2: return .orange
        default: return palette.primaryAccent
        }
    }

    private static func experienceLevel(for key: String) -> Int {
        switch key {
        case "onb.level.advanced": return 3
        case "onb.level.intermediate": return 2
        default: return 1
        }
    }

    private static func titleKey(for goalKey: String) -> String {
        switch goalKey {
        case "onb.goal.strength": return "course.adaptive.title.strength"
        case "onb.goal.calm": return "course.adaptive.title.calm"
        default: return "course.adaptive.title.flexibility"
        }
    }

    private static func posePool(for goalKey: String, level: Int) -> [String] {
        let available = Set(YogaLibrary.poses(forLevel: level).map { $0.key })
        let emphasis: [String]
        switch goalKey {
        case "onb.goal.strength":
            emphasis = ["plank", "boat", "utkatasana", "warrior_i", "warrior_ii", "half_moon", "bakasana"]
        case "onb.goal.calm":
            emphasis = ["balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend", "cobra"]
        default:
            emphasis = ["downward_dog", "seated_forward_bend", "triangle", "pigeon", "cobra", "seated_twist", "camel"]
        }
        let filtered = emphasis.filter { available.contains($0) }
        return filtered.isEmpty ? Array(available) : filtered
    }
}
