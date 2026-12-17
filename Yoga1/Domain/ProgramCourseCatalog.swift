import Foundation
import SwiftData
internal import SwiftUI

@MainActor
enum ProgramCourseCatalog {
    private static let fallbackCopy: [String: (title: String, desc: String)] = [
        "program.flexibility.title": ("Flexibility Journey", "Gentle mobility and lengthening over 14 days."),
        "program.strength.title": ("Core Strength Builder", "Standing and core-focused strength over 14 days."),
        "program.calm.title": ("Calm & Restoration", "Restorative poses to settle the nervous system."),
        "program.morning.title": ("Morning Energy", "Wake up the spine, hips, and breath in 7 days."),
        "program.desk_spine.title": ("Desk & Spine Reset", "Release neck, shoulder, and lower-back tension over 10 days."),
        "program.deep_sleep.title": ("Deep Sleep Wind-Down", "Slow, floor-based evening practices for restful nights."),
        "program.hip_unlock.title": ("Hip & Mobility Unlock", "Progressive hip openers and lower-body mobility in 14 days."),
        "program.core_balance.title": ("Core & Balance Power", "Build deep trunk stability and steady single-leg balance."),
        "program.stress_detox.title": ("Stress Detox & Reset", "Grounded restorative postures to quiet an overloaded mind."),
        "course.adaptive.title.flexibility": ("Adaptive Flexibility", "Personalized daily sessions for mobility."),
        "course.adaptive.title.strength": ("Adaptive Strength", "Personalized daily sessions for strength."),
        "course.adaptive.title.calm": ("Adaptive Calm", "Personalized daily sessions for restoration."),
        "Flexibility Journey": ("Flexibility Journey", "Gentle mobility and lengthening over 14 days."),
        "Core Strength Builder": ("Core Strength Builder", "Standing and core-focused strength over 14 days."),
        "Calm & Restoration": ("Calm & Restoration", "Restorative poses to settle the nervous system.")
    ]

    private static let predefinedSpecs: [PredefinedCourseSpec] = [
        PredefinedCourseSpec(
            title: "program.flexibility.title",
            desc: "program.flexibility.desc",
            level: 1,
            daysCount: 14,
            poses: ["cat_cow", "seated_side_stretch", "puppy_pose", "downward_dog", "cobra", "low_lunge", "standing_forward_fold"]
        ),
        PredefinedCourseSpec(
            title: "program.strength.title",
            desc: "program.strength.desc",
            level: 2,
            daysCount: 14,
            poses: ["tadasana", "warrior_i", "warrior_ii", "low_lunge", "utkatasana", "plank", "boat"]
        ),
        PredefinedCourseSpec(
            title: "program.calm.title",
            desc: "program.calm.desc",
            level: 1,
            daysCount: 14,
            poses: ["cat_cow", "thread_the_needle", "happy_baby", "supine_twist", "legs_up_wall", "balasana", "corpse"]
        ),
        PredefinedCourseSpec(
            title: "program.morning.title",
            desc: "program.morning.desc",
            level: 1,
            daysCount: 7,
            poses: ["cat_cow", "seated_side_stretch", "downward_dog", "low_lunge", "warrior_i", "tadasana", "sphinx"]
        ),
        PredefinedCourseSpec(
            title: "program.desk_spine.title",
            desc: "program.desk_spine.desc",
            level: 1,
            daysCount: 10,
            poses: [
                "neck_release", "thread_the_needle", "cat_cow", "puppy_pose", "seated_side_stretch",
                "sphinx", "seated_twist", "standing_forward_fold", "bridge", "corpse"
            ]
        ),
        PredefinedCourseSpec(
            title: "program.deep_sleep.title",
            desc: "program.deep_sleep.desc",
            level: 1,
            daysCount: 7,
            poses: ["neck_release", "thread_the_needle", "happy_baby", "supine_twist", "legs_up_wall", "balasana", "corpse"]
        ),
        PredefinedCourseSpec(
            title: "program.hip_unlock.title",
            desc: "program.hip_unlock.desc",
            level: 2,
            daysCount: 14,
            poses: ["cat_cow", "low_lunge", "lizard_lunge", "malasana", "triangle", "happy_baby", "supine_twist"]
        ),
        PredefinedCourseSpec(
            title: "program.core_balance.title",
            desc: "program.core_balance.desc",
            level: 2,
            daysCount: 14,
            poses: ["tadasana", "vrksasana", "malasana", "warrior_ii", "utkatasana", "plank", "boat"]
        ),
        PredefinedCourseSpec(
            title: "program.stress_detox.title",
            desc: "program.stress_detox.desc",
            level: 1,
            daysCount: 7,
            poses: ["thread_the_needle", "puppy_pose", "standing_forward_fold", "supine_twist", "legs_up_wall", "balasana", "corpse"]
        )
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
        var changed = generateAdaptiveCourse(courses: courses, goalKey: goalKey, levelKey: levelKey, context: context)
        for spec in predefinedSpecs where generatePredefinedCourse(courses: courses, spec: spec, context: context) {
            changed = true
        }
        if changed { try? context.save() }
    }

    private struct PredefinedCourseSpec {
        let title: String
        let desc: String
        let level: Int
        let daysCount: Int
        let poses: [String]
    }

    private static func generateAdaptiveCourse(courses: [YogaCourse], goalKey: String, levelKey: String, context: ModelContext) -> Bool {
        if courses.contains(where: { $0.title.hasPrefix("course.adaptive.title.") }) { return false }
        let adaptiveTitleKey = titleKey(for: goalKey)
        let level = experienceLevel(for: levelKey)
        let pool = posePool(for: goalKey, level: level)
        let course = YogaCourse(title: adaptiveTitleKey, desc: "course.adaptive.desc", level: level)
        context.insert(course)
        for dayIndex in 1...30 {
            let day = CourseDay(dayNumber: dayIndex, isCompleted: false, poseName: pool[(dayIndex - 1) % pool.count], durationMinutes: 8 + (dayIndex / 4))
            context.insert(day)
            course.days.append(day)
        }
        return true
    }

    private static func generatePredefinedCourse(courses: [YogaCourse], spec: PredefinedCourseSpec, context: ModelContext) -> Bool {
        if courses.contains(where: { $0.title == spec.title }) { return false }
        let course = YogaCourse(title: spec.title, desc: spec.desc, level: spec.level)
        context.insert(course)
        for dayIndex in 1...max(1, spec.daysCount) {
            let day = CourseDay(
                dayNumber: dayIndex,
                isCompleted: false,
                poseName: spec.poses[(dayIndex - 1) % spec.poses.count],
                durationMinutes: 10 + (dayIndex / 3)
            )
            context.insert(day)
            course.days.append(day)
        }
        return true
    }

    static func localizedTitle(for course: YogaCourse) -> String {
        let resolved = L(course.title)
        return resolved != course.title ? resolved : (fallbackCopy[course.title]?.title ?? course.title)
    }

    static func localizedDesc(for course: YogaCourse) -> String {
        if course.desc == "course.adaptive.desc" {
            return L(course.desc, course.days.count)
        }
        let resolved = L(course.desc)
        return resolved != course.desc ? resolved : (fallbackCopy[course.title]?.desc ?? course.desc)
    }

    static func coverImage(for course: YogaCourse) -> UIImage? {
        let key = course.title.lowercased()
        if key.contains("adaptive") { return UIImage(named: "program_adaptive") }
        if key.contains("morning") {
            return UIImage(named: "program_morning") ?? UIImage(named: "program_strength")
        }
        if key.contains("desk_spine") {
            return UIImage(named: "program_desk_spine") ?? UIImage(named: "program_flexibility")
        }
        if key.contains("deep_sleep") {
            return UIImage(named: "program_deep_sleep") ?? UIImage(named: "program_calm")
        }
        if key.contains("hip_unlock") {
            return UIImage(named: "program_hip_unlock") ?? UIImage(named: "program_flexibility")
        }
        if key.contains("core_balance") {
            return UIImage(named: "program_core_balance") ?? UIImage(named: "program_strength")
        }
        if key.contains("stress_detox") {
            return UIImage(named: "program_stress_detox") ?? UIImage(named: "program_calm")
        }
        if key.contains("flexibility") {
            return UIImage(named: "program_flexibility") ?? UIImage(named: "category_flexibility")
        }
        if key.contains("strength") {
            return UIImage(named: "program_strength") ?? UIImage(named: "category_strength")
        }
        return UIImage(named: "program_calm") ?? UIImage(named: "category_restorative")
    }

    static func paletteFor(_ course: YogaCourse, palette: SanctuaryPalette) -> [Color] {
        let key = course.title.lowercased()
        if key.contains("flexibility") { return [.orange, .pink] }
        if key.contains("strength") { return [.red, .purple] }
        if key.contains("calm") { return [.indigo, .cyan] }
        if key.contains("morning") { return [.orange, .yellow] }
        if key.contains("desk_spine") { return [.mint, .teal] }
        if key.contains("deep_sleep") { return [.indigo, .purple] }
        if key.contains("hip_unlock") { return [.teal, .cyan] }
        if key.contains("core_balance") { return [.purple, .pink] }
        if key.contains("stress_detox") { return [.mint, .indigo] }
        return [palette.primaryAccent, palette.secondaryAccent]
    }

    static func iconFor(_ course: YogaCourse) -> String {
        let key = course.title.lowercased()
        if key.contains("flexibility") { return "figure.cooldown" }
        if key.contains("strength") { return "bolt.heart.fill" }
        if key.contains("calm") { return "heart.fill" }
        if key.contains("morning") { return "sunrise.fill" }
        if key.contains("desk_spine") { return "figure.stand" }
        if key.contains("deep_sleep") { return "moon.zzz.fill" }
        if key.contains("hip_unlock") { return "figure.walk" }
        if key.contains("core_balance") { return "scalemass.fill" }
        if key.contains("stress_detox") { return "leaf.fill" }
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
            emphasis = ["plank", "boat", "utkatasana", "warrior_i", "warrior_ii", "half_moon", "bakasana", "low_lunge", "malasana"]
        case "onb.goal.calm":
            emphasis = [
                "balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend",
                "cobra", "happy_baby", "supine_twist", "legs_up_wall", "thread_the_needle"
            ]
        default:
            emphasis = [
                "downward_dog", "seated_forward_bend", "triangle", "pigeon", "cobra",
                "seated_twist", "camel", "puppy_pose", "lizard_lunge", "standing_forward_fold", "seated_side_stretch"
            ]
        }
        let filtered = emphasis.filter { available.contains($0) }
        return filtered.isEmpty ? Array(available) : filtered
    }
}
