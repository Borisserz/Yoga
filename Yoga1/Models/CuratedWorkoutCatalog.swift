import Foundation
internal import SwiftUI

/// A complete, multi-pose guided yoga workout assembled from bundled studio poses.
struct CuratedYogaWorkout: Identifiable, Hashable {
    let id: String
    let titleKey: String
    let subtitleKey: String
    let focusKey: String
    let category: PoseCategory
    let intensity: PracticeIntensity
    let level: Int
    let minutes: Int
    let poseKeys: [String]
    let breathTitleKey: String?

    var title: String { L(titleKey) }
    var subtitle: String { L(subtitleKey) }
    var focusLabel: String { L(focusKey) }

    var poses: [YogaPose] {
        let lookup = Dictionary(uniqueKeysWithValues: YogaLibrary.poses.map { ($0.key, $0) })
        return poseKeys.compactMap { lookup[$0] }
    }

    func toDailyPlan() -> DailyPlan {
        let resolvedPoses = poses
        let breath = breathTitleKey.flatMap { key in
            YogaLibrary.breathPatterns.first(where: { $0.titleKey == key })
        }
        return DailyPlan(
            title: title,
            focusLabel: focusLabel,
            poses: resolvedPoses,
            breath: breath,
            totalMinutes: minutes,
            rationaleChips: [focusLabel, L("%lld poses", resolvedPoses.count), L("%lld min", minutes)],
            isEaseBack: intensity == .restore,
            intensity: intensity,
            gradient: resolvedPoses.first?.gradient ?? [.mint, .teal],
            archetype: nil,
            subtitle: subtitle,
            styleBadge: category.title,
            symbolName: category.icon,
            goalLabel: focusLabel
        )
    }
}

/// Curated multi-pose workouts shown on the Practice tab alongside the full 38-pose library.
enum CuratedWorkoutCatalog {
    static let all: [CuratedYogaWorkout] = [
        CuratedYogaWorkout(
            id: "morning_wakeup",
            titleKey: "workout.morning_wakeup.title",
            subtitleKey: "workout.morning_wakeup.subtitle",
            focusKey: "workout.morning_wakeup.focus",
            category: .flexibility,
            intensity: .balanced,
            level: 1,
            minutes: 8,
            poseKeys: ["neck_release", "cat_cow", "downward_dog", "low_lunge", "warrior_i", "tadasana"],
            breathTitleKey: "breath.deep"
        ),
        CuratedYogaWorkout(
            id: "healthy_back",
            titleKey: "workout.healthy_back.title",
            subtitleKey: "workout.healthy_back.subtitle",
            focusKey: "workout.healthy_back.focus",
            category: .restorative,
            intensity: .restore,
            level: 1,
            minutes: 10,
            poseKeys: ["thread_the_needle", "puppy_pose", "cat_cow", "sphinx", "cobra", "balasana"],
            breathTitleKey: "breath.coherent"
        ),
        CuratedYogaWorkout(
            id: "deep_hips",
            titleKey: "workout.deep_hips.title",
            subtitleKey: "workout.deep_hips.subtitle",
            focusKey: "workout.deep_hips.focus",
            category: .flexibility,
            intensity: .balanced,
            level: 1,
            minutes: 12,
            poseKeys: ["malasana", "low_lunge", "lizard_lunge", "butterfly", "pigeon", "happy_baby"],
            breathTitleKey: "breath.deep"
        ),
        CuratedYogaWorkout(
            id: "core_warrior",
            titleKey: "workout.core_warrior.title",
            subtitleKey: "workout.core_warrior.subtitle",
            focusKey: "workout.core_warrior.focus",
            category: .strength,
            intensity: .energize,
            level: 2,
            minutes: 11,
            poseKeys: ["plank", "side_plank", "warrior_ii", "utkatasana", "boat", "bridge"],
            breathTitleKey: "breath.box"
        ),
        CuratedYogaWorkout(
            id: "full_flexibility",
            titleKey: "workout.full_flexibility.title",
            subtitleKey: "workout.full_flexibility.subtitle",
            focusKey: "workout.full_flexibility.focus",
            category: .flexibility,
            intensity: .balanced,
            level: 2,
            minutes: 14,
            poseKeys: ["standing_forward_fold", "wide_legged_fold", "downward_dog", "triangle", "bow_pose", "seated_forward_bend", "seated_twist"],
            breathTitleKey: "breath.coherent"
        ),
        CuratedYogaWorkout(
            id: "balance_focus",
            titleKey: "workout.balance_focus.title",
            subtitleKey: "workout.balance_focus.subtitle",
            focusKey: "workout.balance_focus.focus",
            category: .balance,
            intensity: .balanced,
            level: 2,
            minutes: 9,
            poseKeys: ["tadasana", "vrksasana", "eagle_pose", "warrior_iii", "half_moon", "seated_side_stretch"],
            breathTitleKey: "breath.alternate"
        ),
        CuratedYogaWorkout(
            id: "desk_reset",
            titleKey: "workout.desk_reset.title",
            subtitleKey: "workout.desk_reset.subtitle",
            focusKey: "workout.desk_reset.focus",
            category: .restorative,
            intensity: .restore,
            level: 1,
            minutes: 7,
            poseKeys: ["neck_release", "seated_side_stretch", "thread_the_needle", "puppy_pose", "standing_forward_fold"],
            breathTitleKey: "breath.box"
        ),
        CuratedYogaWorkout(
            id: "evening_sleep",
            titleKey: "workout.evening_sleep.title",
            subtitleKey: "workout.evening_sleep.subtitle",
            focusKey: "workout.evening_sleep.focus",
            category: .restorative,
            intensity: .restore,
            level: 1,
            minutes: 12,
            poseKeys: ["butterfly", "balasana", "happy_baby", "supine_twist", "legs_up_wall", "corpse"],
            breathTitleKey: "breath.relax_478"
        )
    ]
}
