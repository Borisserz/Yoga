import Foundation
internal import SwiftUI

/// Assembles a physiologically balanced, level-appropriate `DailyPlan` for a
/// specific `CourseDay` so course workouts follow a warm-up → main → peak → cool-down
/// arc instead of repeating alphabetical poses.
enum CourseSessionPlanner {
    private static let closingSoftnessRank: [String: Int] = [
        "corpse": 4, "legs_up_wall": 3, "balasana": 2, "happy_baby": 1
    ]

    static func buildPlan(
        for day: CourseDay,
        courseTitleKey: String? = nil,
        courseLevel: Int? = nil
    ) -> DailyPlan {
        let primaryPose = YogaLibrary.poses.first { $0.key == day.poseName }
        let level = max(1, min(3, courseLevel ?? primaryPose?.level ?? 1))
        let config = goalConfig(for: courseTitleKey, fallbackPose: primaryPose)

        let generated = FlowBuilderEngine.build(
            request: FlowBuilderRequest(
                goal: config.goal,
                focusZones: config.zones,
                level: level,
                durationMinutes: day.durationMinutes,
                includeBreathing: true,
                customTitle: YogaLibrary.displayName(forKey: day.poseName)
            )
        )

        var selectedPoses = generated.poses
        if let primaryPose, !selectedPoses.contains(where: { $0.key == primaryPose.key }) {
            selectedPoses.insert(primaryPose, at: 0)
        }

        if selectedPoses.isEmpty, let fallback = YogaLibrary.poses(forLevel: level).first {
            selectedPoses = [fallback]
        }

        let ordered = orderByArc(selectedPoses)
        let clampedCount = min(max(5, ordered.count), 10)
        let trimmed = trimPreservingPrimaryAndArc(ordered, maxCount: clampedCount, primaryKey: day.poseName)
        let scaledPoses = scaleHoldSecondsIfNeeded(trimmed, targetMinutes: day.durationMinutes)
        let gradient = primaryPose?.gradient ?? scaledPoses.first?.gradient ?? [.mint, .teal]

        var chips: [String] = [
            L("%lld min", day.durationMinutes),
            L("%lld poses", scaledPoses.count)
        ]
        if let breath = generated.breathPattern {
            chips.append(breath.title)
        }

        return DailyPlan(
            title: YogaLibrary.displayName(forKey: day.poseName),
            focusLabel: L("Day %lld", day.dayNumber),
            poses: scaledPoses,
            breath: generated.breathPattern,
            totalMinutes: day.durationMinutes,
            rationaleChips: chips,
            isEaseBack: false,
            intensity: config.intensity,
            gradient: gradient
        )
    }

    private struct GoalConfig {
        let goal: FlowGoal
        let zones: Set<BodyFocusZone>
        let intensity: PracticeIntensity
    }

    private static let courseKeyRules: [(match: String, config: GoalConfig)] = [
        ("deep_sleep", GoalConfig(goal: .sleep, zones: [.calm, .hips, .back], intensity: .restore)),
        ("stress_detox", GoalConfig(goal: .stressRelief, zones: [.calm, .back, .neck], intensity: .restore)),
        ("calm", GoalConfig(goal: .stressRelief, zones: [.calm, .back, .neck], intensity: .restore)),
        ("desk_spine", GoalConfig(goal: .mobility, zones: [.neck, .shoulders, .back], intensity: .balanced)),
        ("morning", GoalConfig(goal: .energy, zones: [.back, .hips, .shoulders], intensity: .energize)),
        ("hip_unlock", GoalConfig(goal: .flexibility, zones: [.hips, .hamstrings], intensity: .balanced)),
        ("core_balance", GoalConfig(goal: .balance, zones: [.core, .hips], intensity: .energize)),
        ("strength", GoalConfig(goal: .strength, zones: [.core, .hips, .shoulders], intensity: .energize)),
        ("flexibility", GoalConfig(goal: .flexibility, zones: [.hamstrings, .hips, .back], intensity: .balanced))
    ]

    private static func goalConfig(for courseTitleKey: String?, fallbackPose: YogaPose?) -> GoalConfig {
        let key = (courseTitleKey ?? "").lowercased()
        if let matched = courseKeyRules.first(where: { key.contains($0.match) }) {
            return matched.config
        }

        let zones = fallbackPose?.focusZones ?? [.back, .hips]
        switch fallbackPose?.category {
        case .strength:
            return GoalConfig(goal: .strength, zones: zones, intensity: .energize)
        case .balance:
            return GoalConfig(goal: .balance, zones: zones, intensity: .balanced)
        case .restorative:
            return GoalConfig(goal: .stressRelief, zones: zones, intensity: .restore)
        default:
            return GoalConfig(goal: .mobility, zones: zones, intensity: .balanced)
        }
    }

    private static func trimPreservingPrimaryAndArc(
        _ ordered: [YogaPose],
        maxCount: Int,
        primaryKey: String
    ) -> [YogaPose] {
        guard ordered.count > maxCount else { return ordered }
        var kept = ordered
        while kept.count > maxCount {
            if let dropIndex = kept.indices.reversed().first(where: { idx in
                let pose = kept[idx]
                return pose.key != primaryKey && pose.arcPhase == .main
            }) {
                kept.remove(at: dropIndex)
            } else if let dropIndex = kept.indices.first(where: { kept[$0].key != primaryKey }) {
                kept.remove(at: dropIndex)
            } else {
                break
            }
        }
        return orderByArc(kept)
    }

    private static func scaleHoldSecondsIfNeeded(_ poses: [YogaPose], targetMinutes: Int) -> [YogaPose] {
        guard !poses.isEmpty else { return [] }
        let targetSeconds = max(60, targetMinutes * 60)
        let currentSeconds = poses.reduce(0) { $0 + max(10, $1.holdSeconds) }
        guard currentSeconds < targetSeconds else { return poses }

        let extra = targetSeconds - currentSeconds
        let perPoseExtra = max(1, extra / poses.count)
        var remainder = extra - perPoseExtra * poses.count

        return poses.map { pose in
            let add = perPoseExtra + (remainder > 0 ? 1 : 0)
            if remainder > 0 { remainder -= 1 }
            return YogaPose(
                key: pose.key,
                sanskrit: pose.sanskrit,
                level: pose.level,
                holdSeconds: min(90, pose.holdSeconds + add),
                gradient: pose.gradient,
                category: pose.category,
                stepCount: pose.stepCount,
                focusZones: pose.focusZones,
                arcPhase: pose.arcPhase
            )
        }
    }

    private static func orderByArc(_ poses: [YogaPose]) -> [YogaPose] {
        var seen: Set<String> = []
        let unique = poses.filter { seen.insert($0.key).inserted }
        let warmups = unique.filter { $0.arcPhase == .warmup }
        let mains = unique.filter { $0.arcPhase == .main }
        let peaks = unique.filter { $0.arcPhase == .peak }
        let cooldowns = unique.filter { $0.arcPhase == .cooldown }.sorted { lhs, rhs in
            (closingSoftnessRank[lhs.key] ?? 0) < (closingSoftnessRank[rhs.key] ?? 0)
        }
        return warmups + mains + peaks + cooldowns
    }
}
