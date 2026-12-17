import Foundation
internal import SwiftUI

enum AchievementCategory: String, CaseIterable, Identifiable, Sendable {
    case consistency
    case practice
    case mindfulness
    case sanctuary

    var id: String { rawValue }
    var title: String { L("ach.cat.\(rawValue)") }
}

struct AchievementDefinition: Identifiable, Hashable, Sendable {
    let id: String
    let category: AchievementCategory
    let icon: String
    let gradient: [Color]
    let fallbackTitle: String
    let fallbackDescription: String

    var title: String {
        let resolved = L(id)
        return resolved == id ? fallbackTitle : resolved
    }

    var description: String {
        let key = id + ".desc"
        let resolved = L(key)
        return resolved == key ? fallbackDescription : resolved
    }

    static func resolvedTitle(forKey key: String) -> String {
        allAchievements.first { $0.id == key }?.title ?? L(key)
    }

    static func resolvedDesc(forKey key: String) -> String {
        allAchievements.first { $0.id == key }?.description ?? L(key + ".desc")
    }

    static let allAchievements: [AchievementDefinition] = [
        AchievementDefinition(
            id: "achievement.first_step",
            category: .practice,
            icon: "figure.yoga",
            gradient: [.indigo, .cyan],
            fallbackTitle: "First Step",
            fallbackDescription: "Complete your first practice session."
        ),
        AchievementDefinition(
            id: "achievement.streak_7",
            category: .consistency,
            icon: "flame.fill",
            gradient: [.orange, .pink],
            fallbackTitle: "7-Day Streak",
            fallbackDescription: "Practice on 7 days in a row."
        ),
        AchievementDefinition(
            id: "achievement.streak_14",
            category: .consistency,
            icon: "flame.circle.fill",
            gradient: [.orange, .red],
            fallbackTitle: "Two-Week Flow",
            fallbackDescription: "Practice on 14 days in a row."
        ),
        AchievementDefinition(
            id: "achievement.streak_30",
            category: .consistency,
            icon: "bolt.fill",
            gradient: [.purple, .indigo],
            fallbackTitle: "30-Day Streak",
            fallbackDescription: "Keep a 30-day practice streak."
        ),
        AchievementDefinition(
            id: "achievement.early_yogi",
            category: .consistency,
            icon: "sunrise.fill",
            gradient: [.orange, .yellow],
            fallbackTitle: "Early Yogi",
            fallbackDescription: "Practice before 9 AM."
        ),
        AchievementDefinition(
            id: "achievement.night_owl",
            category: .consistency,
            icon: "moon.stars.fill",
            gradient: [.indigo, .blue],
            fallbackTitle: "Moonlight Mat",
            fallbackDescription: "Unwind with a practice after 9 PM."
        ),
        AchievementDefinition(
            id: "achievement.minutes_60",
            category: .practice,
            icon: "clock.fill",
            gradient: [.mint, .teal],
            fallbackTitle: "First Hour",
            fallbackDescription: "Accumulate 60 minutes of practice."
        ),
        AchievementDefinition(
            id: "achievement.minutes_300",
            category: .practice,
            icon: "hourglass.circle.fill",
            gradient: [.teal, .blue],
            fallbackTitle: "Five Hours in Flow",
            fallbackDescription: "Accumulate 300 minutes of practice."
        ),
        AchievementDefinition(
            id: "achievement.minutes_1000",
            category: .practice,
            icon: "crown.fill",
            gradient: [.yellow, .orange],
            fallbackTitle: "Thousand-Minute Sage",
            fallbackDescription: "Accumulate 1,000 minutes of practice."
        ),
        AchievementDefinition(
            id: "achievement.mastery_5",
            category: .practice,
            icon: "checkmark.seal.fill",
            gradient: [.teal, .blue],
            fallbackTitle: "Pose Explorer",
            fallbackDescription: "Practice 5 different poses."
        ),
        AchievementDefinition(
            id: "achievement.mastery_10",
            category: .practice,
            icon: "star.circle.fill",
            gradient: [.mint, .indigo],
            fallbackTitle: "10-Pose Adept",
            fallbackDescription: "Practice 10 different poses."
        ),
        AchievementDefinition(
            id: "achievement.mastery_all",
            category: .practice,
            icon: "sparkles",
            gradient: [.purple, .pink],
            fallbackTitle: "Complete Studio",
            fallbackDescription: "Practice every pose in the studio."
        ),
        AchievementDefinition(
            id: "achievement.ai_precision_90",
            category: .practice,
            icon: "camera.viewfinder",
            gradient: [.mint, .cyan],
            fallbackTitle: "Precision Alignment",
            fallbackDescription: "Score 90% or higher with the AI coach."
        ),
        AchievementDefinition(
            id: "achievement.zen",
            category: .mindfulness,
            icon: "heart.fill",
            gradient: [.mint, .green],
            fallbackTitle: "Inner Peace",
            fallbackDescription: "Finish a meditation session."
        ),
        AchievementDefinition(
            id: "achievement.breath_guru",
            category: .mindfulness,
            icon: "wind",
            gradient: [.cyan, .blue],
            fallbackTitle: "Breath Guru",
            fallbackDescription: "Complete a full breathing coach pattern."
        ),
        AchievementDefinition(
            id: "achievement.journal_entry",
            category: .mindfulness,
            icon: "doc.plaintext.fill",
            gradient: [.pink, .purple],
            fallbackTitle: "Journal Keeper",
            fallbackDescription: "Write your first journal entry."
        ),
        AchievementDefinition(
            id: "achievement.sanctuary_grove",
            category: .sanctuary,
            icon: "tree.fill",
            gradient: [Color(hex: 0x4F7A65), Color(hex: 0x3DD6B5)],
            fallbackTitle: "Bamboo Keeper",
            fallbackDescription: "Grow your Living Sanctuary to Stage 3."
        ),
        AchievementDefinition(
            id: "achievement.sanctuary_eternal",
            category: .sanctuary,
            icon: "building.columns.fill",
            gradient: [Color(hex: 0x3DD6B5), Color(hex: 0xE5B869)],
            fallbackTitle: "Eternal Sanctuary",
            fallbackDescription: "Reach Stage 6 in your Living Sanctuary."
        )
    ]

    private static let studioPoseKeys = Set(YogaLibrary.poses.map(\.key))

    static func practicedStudioPoseKeys(for sessions: [SessionRecord]) -> Set<String> {
        var collected = Set<String>()
        for session in sessions {
            if let key = session.poseKey {
                collected.insert(key)
            }
            if let keys = session.poseKeys {
                collected.formUnion(keys)
            }
        }
        return collected.intersection(studioPoseKeys)
    }

    @MainActor
    private static func practicedStudioPoseCount(for app: AppState) -> Int {
        practicedStudioPoseKeys(for: app.sessions).count
    }

    @MainActor
    private static func bestAIAccuracyPercent(for app: AppState) -> Int {
        let bestRecorded = app.sessions
            .compactMap(\.accuracy)
            .map { Int(($0 * 100).rounded()) }
            .max() ?? 0
        return max(app.lastSessionScore, bestRecorded)
    }

    @MainActor
    private static func milestoneStatus(for id: String, app: AppState) -> (progress: Double, isMet: Bool) {
        let uniquePoses = practicedStudioPoseCount(for: app)
        let targets: [String: (current: Int, goal: Int)] = [
            "achievement.first_step": (app.sessions.isEmpty ? 0 : 1, 1),
            "achievement.streak_7": (app.streakDays, 7),
            "achievement.streak_14": (app.streakDays, 14),
            "achievement.streak_30": (app.streakDays, 30),
            "achievement.minutes_60": (app.completedMinutes, 60),
            "achievement.minutes_300": (app.completedMinutes, 300),
            "achievement.minutes_1000": (app.completedMinutes, 1000),
            "achievement.mastery_5": (uniquePoses, 5),
            "achievement.mastery_10": (uniquePoses, 10),
            "achievement.mastery_all": (uniquePoses, max(1, studioPoseKeys.count)),
            "achievement.ai_precision_90": (bestAIAccuracyPercent(for: app), 90),
            "achievement.sanctuary_grove": (app.totalXP, SanctuaryStage.bambooGrove.minimumXP),
            "achievement.sanctuary_eternal": (app.totalXP, SanctuaryStage.eternalSanctuary.minimumXP),
            "achievement.journal_entry": (app.journalEntries.isEmpty ? 0 : 1, 1)
        ]
        guard let target = targets[id] else { return (0, false) }
        let ratio = min(1.0, max(0.0, Double(target.current) / Double(max(1, target.goal))))
        return (ratio, target.current >= target.goal)
    }

    @MainActor
    func progress(for app: AppState) -> Double {
        if app.earnedAchievements.contains(id) { return 1.0 }
        return Self.milestoneStatus(for: id, app: app).progress
    }

    @MainActor
    static func newlyUnlockedKeys(for app: AppState, at date: Date = Date()) -> [String] {
        let hour = Calendar.current.component(.hour, from: date)
        return allAchievements.compactMap { definition in
            let id = definition.id
            guard !app.earnedAchievements.contains(id) else { return nil }
            switch id {
            case "achievement.early_yogi":
                return (!app.sessions.isEmpty && hour < 9) ? id : nil
            case "achievement.night_owl":
                return (!app.sessions.isEmpty && hour >= 21) ? id : nil
            default:
                return milestoneStatus(for: id, app: app).isMet ? id : nil
            }
        }
    }
}
