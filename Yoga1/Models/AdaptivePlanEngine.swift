internal import SwiftUI
import Foundation

// MARK: - Intensity

/// How demanding today's session should feel. Chosen automatically from the
/// user's habits, but overridable on the Today screen.
enum PracticeIntensity: String, CaseIterable, Identifiable, Hashable {
    case restore
    case balanced
    case energize

    var id: String { rawValue }
    var title: String { L("intensity.\(rawValue)") }

    var icon: String {
        switch self {
        case .restore: return "moon.stars.fill"
        case .balanced: return "circle.lefthalf.filled"
        case .energize: return "bolt.fill"
        }
    }
}

// MARK: - Daily plan

/// A ready-to-practice session tailored to the user for a given day.
struct DailyPlan: Identifiable {
    let id = UUID()
    let title: String
    let focusLabel: String
    let poses: [YogaPose]
    let breath: BreathPattern?
    let totalMinutes: Int
    let rationaleChips: [String]
    let isEaseBack: Bool
    let intensity: PracticeIntensity
    let gradient: [Color]
    var archetype: DailyPracticeArchetype?
    var subtitle: String?
    var styleBadge: String?
    var symbolName: String?
    var goalLabel: String?
}

// MARK: - Engine

/// Builds the adaptive "Today" plan. Deterministic for a given day & variant offset,
/// rotating themed archetypes and avoiding repeating poses from recent sessions.
enum AdaptivePlanEngine {

    /// Maps a focus area / pain point to poses that address it.
    static let focusMap: [String: [String]] = [
        "onb.focus.back": ["cat_cow", "sphinx", "thread_the_needle", "cobra", "bridge", "supine_twist"],
        "onb.focus.hips": ["low_lunge", "malasana", "lizard_lunge", "happy_baby", "pigeon", "vrksasana"],
        "onb.focus.shoulders": ["neck_release", "puppy_pose", "thread_the_needle", "downward_dog", "cobra", "camel"],
        "onb.focus.stress": ["neck_release", "balasana", "legs_up_wall", "supine_twist", "corpse"],
        "onb.focus.sleep": ["legs_up_wall", "happy_baby", "supine_twist", "balasana", "corpse"],
        "onb.focus.balance": ["tadasana", "vrksasana", "malasana", "warrior_ii", "half_moon"]
    ]

    /// Restorative poses used to close a session on a calm note.
    static let restorativeKeys: Set<String> = ["balasana", "corpse", "legs_up_wall", "happy_baby", "supine_twist"]

    static func plan(
        for app: AppState,
        intensity override: PracticeIntensity? = nil,
        archetypeOverride: DailyPracticeArchetype? = nil,
        variantOffset: Int = 0,
        date: Date = Date()
    ) -> DailyPlan {
        let baseLevel = level(for: app.onboardingLevelKey)
        let resolvedIntensity = archetypeOverride?.intensity ?? override ?? recommendedIntensity(for: app)
        let isGapRestore = resolvedIntensity == .restore && !app.sessions.isEmpty && (app.daysSinceLastSession ?? 0) >= 2
        let isEaseBack = archetypeOverride == .easeBack || (isGapRestore && override == nil && archetypeOverride == nil && variantOffset == 0)

        let archetype = archetypeOverride ?? selectArchetype(
            for: app,
            intensity: resolvedIntensity,
            isEaseBack: isEaseBack,
            variantOffset: variantOffset,
            date: date
        )

        let effectiveLevel = resolvedIntensity == .restore ? min(baseLevel, 2) : baseLevel
        let available = YogaLibrary.poses(forLevel: effectiveLevel)
        let byKey = Dictionary(uniqueKeysWithValues: available.map { ($0.key, $0) })
        let count = max(3, min(8, Int((Double(app.sessionLengthMinutes) / 3.0).rounded())))

        var selector = PoseSelector(
            app: app,
            archetype: archetype,
            intensity: resolvedIntensity,
            available: byKey,
            date: date
        )
        let chosen = arrange(selector.select(count: count, variantOffset: variantOffset))
        let total = max(app.sessionLengthMinutes, count * 2)

        return DailyPlan(
            title: archetype.title,
            focusLabel: focusLabel(for: app),
            poses: chosen,
            breath: breathPattern(for: archetype, intensity: resolvedIntensity, goal: app.onboardingGoalKey),
            totalMinutes: total,
            rationaleChips: rationale(for: app, archetype: archetype, intensity: resolvedIntensity, minutes: total),
            isEaseBack: isEaseBack,
            intensity: resolvedIntensity,
            gradient: archetype.gradient,
            archetype: archetype,
            subtitle: archetype.subtitle,
            styleBadge: archetype.styleTag,
            symbolName: archetype.symbolName,
            goalLabel: L(app.onboardingGoalKey)
        )
    }

    /// Picks intensity from recent behaviour and mood check-in: ease back after a gap,
    /// honour tiredness/high energy, or push when recent AI form scores are strong.
    static func recommendedIntensity(for app: AppState) -> PracticeIntensity {
        if let gap = app.daysSinceLastSession, gap >= 2, !app.sessions.isEmpty {
            return .restore
        }
        switch app.moodKey {
        case "mood.tired", "mood.relaxed": return .restore
        case "mood.energized": return .energize
        case "mood.focused": return .balanced
        default: break
        }
        let recent = app.sessions.suffix(3).compactMap { $0.accuracy }
        if !recent.isEmpty, (recent.reduce(0, +) / Double(recent.count)) >= 0.8 {
            return .energize
        }
        return .balanced
    }

    static func level(for key: String) -> Int {
        switch key {
        case "onb.level.advanced": return 3
        case "onb.level.intermediate": return 2
        default: return 1
        }
    }
}

// MARK: - Archetype, Arc & Helpers

private extension AdaptivePlanEngine {

    static let closingSoftnessRank: [String: Int] = [
        "corpse": 4, "legs_up_wall": 3, "balasana": 2, "happy_baby": 1
    ]

    static func selectArchetype(
        for app: AppState,
        intensity: PracticeIntensity,
        isEaseBack: Bool,
        variantOffset: Int,
        date: Date
    ) -> DailyPracticeArchetype {
        if isEaseBack { return .easeBack }
        let candidates = DailyPracticeArchetype.archetypes(for: intensity, includeEaseBack: false)
        let hour = Calendar.current.component(.hour, from: date)
        let sorted = candidates.sorted { lhs, rhs in
            let lScore = archetypeScore(lhs, app: app, hour: hour)
            let rScore = archetypeScore(rhs, app: app, hour: hour)
            return lScore != rScore ? lScore > rScore : lhs.rawValue < rhs.rawValue
        }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return sorted[(dayOfYear + max(0, variantOffset)) % max(1, sorted.count)]
    }

    static func archetypeScore(_ arch: DailyPracticeArchetype, app: AppState, hour: Int) -> Int {
        var score = 0
        if hour < 12, [.morningAwakening, .vinyasaIgnite, .spineDecompression].contains(arch) { score += 3 }
        if hour >= 18, [.eveningUnwind, .nervousSystemReset, .fullBodyHarmony].contains(arch) { score += 3 }
        for focus in app.focusAreaKeys {
            switch (focus, arch) {
            case ("onb.focus.back", .spineDecompression), ("onb.focus.shoulders", .spineDecompression),
                 ("onb.focus.back", .heartOpenerBoost), ("onb.focus.shoulders", .heartOpenerBoost),
                 ("onb.focus.hips", .hipMobilityFlow), ("onb.focus.hips", .warriorFlow),
                 ("onb.focus.stress", .nervousSystemReset), ("onb.focus.sleep", .eveningUnwind),
                 ("onb.focus.balance", .mindfulBalance):
                score += 4
            default: break
            }
        }
        switch (app.onboardingGoalKey, arch) {
        case ("onb.goal.strength", .coreStrength), ("onb.goal.flexibility", .hipMobilityFlow), ("onb.goal.calm", .nervousSystemReset):
            score += 2
        default: break
        }
        if app.moodKey == "mood.focused", arch == .mindfulBalance { score += 2 }
        if app.moodKey == "mood.tired", arch == .eveningUnwind { score += 2 }
        return score
    }

    static func emphasisKeys(goal: String, intensity: PracticeIntensity) -> [String] {
        switch intensity {
        case .restore:
            return ["neck_release", "cat_cow", "thread_the_needle", "supine_twist", "legs_up_wall", "balasana", "corpse"]
        case .energize:
            return ["plank", "boat", "utkatasana", "warrior_i", "warrior_ii", "half_moon", "bakasana"]
        case .balanced:
            switch goal {
            case "onb.goal.strength":
                return ["plank", "boat", "utkatasana", "warrior_i", "warrior_ii", "half_moon"]
            case "onb.goal.calm":
                return ["balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend", "cobra"]
            default:
                return ["downward_dog", "seated_forward_bend", "triangle", "pigeon", "cobra", "seated_twist", "camel"]
            }
        }
    }

    static func arrange(_ poses: [YogaPose]) -> [YogaPose] {
        let warmups = poses.filter { $0.arcPhase == .warmup }
        let mains = poses.filter { $0.arcPhase == .main }
        let peaks = poses.filter { $0.arcPhase == .peak }
        let cooldowns = poses.filter { $0.arcPhase == .cooldown }.sorted {
            (closingSoftnessRank[$0.key] ?? 0) < (closingSoftnessRank[$1.key] ?? 0)
        }
        return warmups + mains + peaks + cooldowns
    }

    static func breathPattern(for archetype: DailyPracticeArchetype, intensity: PracticeIntensity, goal: String) -> BreathPattern? {
        if let preferred = YogaLibrary.breathPatterns.first(where: { $0.titleKey == archetype.preferredBreathKey }) {
            return preferred
        }
        let fallbackKey: String
        switch intensity {
        case .restore: fallbackKey = "breath.deep"
        case .energize: fallbackKey = "breath.box"
        case .balanced: fallbackKey = (goal == "onb.goal.calm" || goal == "onb.goal.flexibility") ? "breath.coherent" : "breath.box"
        }
        return YogaLibrary.breathPatterns.first { $0.titleKey == fallbackKey } ?? YogaLibrary.breathPatterns.first
    }

    static func focusLabel(for app: AppState) -> String {
        app.focusAreaKeys.first.map { L($0) } ?? L(app.onboardingGoalKey)
    }

    static func rationale(for app: AppState, archetype: DailyPracticeArchetype, intensity: PracticeIntensity, minutes: Int) -> [String] {
        let candidates = [archetype.styleTag, L(app.onboardingGoalKey)]
            + app.focusAreaKeys.prefix(1).map { L($0) }
            + [intensity.title, L("%lld min", minutes)]
        var chips: [String] = []
        var seen: Set<String> = []
        for chip in candidates where !chip.isEmpty && seen.insert(chip).inserted {
            chips.append(chip)
        }
        return chips
    }

    static func daySeed(date: Date, salt: String) -> UInt64 {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let year = Calendar.current.component(.year, from: date)
        var h: UInt64 = 1469598103934665603
        for scalar in salt.unicodeScalars {
            h = (h ^ UInt64(scalar.value)) &* 1099511628211
        }
        return UInt64(year * 1000 + day) &+ h
    }

    struct PoseSelector {
        let app: AppState
        let archetype: DailyPracticeArchetype
        let intensity: PracticeIntensity
        let available: [String: YogaPose]
        let date: Date
        private var picked: [String] = []
        private var seen: Set<String> = []

        init(
            app: AppState,
            archetype: DailyPracticeArchetype,
            intensity: PracticeIntensity,
            available: [String: YogaPose],
            date: Date
        ) {
            self.app = app
            self.archetype = archetype
            self.intensity = intensity
            self.available = available
            self.date = date
        }

        mutating func select(count: Int, variantOffset: Int) -> [YogaPose] {
            let salt = "\(app.onboardingGoalKey)|\(intensity.rawValue)|\(archetype.rawValue)|\(variantOffset)"
            var rng = SeededGenerator(seed: daySeed(date: date, salt: salt))
            let recent = recentKeys()
            let archetypePool = freshnessShuffled(archetype.poseKeys, recent: recent, rng: &rng)
            let focusPool = freshnessShuffled(app.focusAreaKeys.flatMap { focusMap[$0] ?? [] }, recent: recent, rng: &rng)
            let fallbackKeys = emphasisKeys(goal: app.onboardingGoalKey, intensity: intensity) + available.keys.sorted()
            let varietyPool = freshnessShuffled(fallbackKeys, recent: recent, rng: &rng)
            let pools = [archetypePool, focusPool, varietyPool]

            let byKey = available
            pickFirst(where: { byKey[$0]?.arcPhase == .warmup }, from: pools)
            if picked.count < count {
                pickFirst(where: { byKey[$0]?.arcPhase == .cooldown }, from: pools)
            }
            fillQuota(from: archetypePool, target: max(2, Int((Double(count) * 0.55).rounded())), limit: count)
            if !focusPool.isEmpty {
                fillQuota(from: focusPool, target: max(1, Int((Double(count) * 0.30).rounded())), limit: count)
            }
            for pool in [archetypePool, varietyPool, focusPool] where picked.count < count {
                for key in pool where picked.count < count {
                    appendUnique(key)
                }
            }
            return Array(picked.prefix(count)).compactMap { available[$0] }
        }

        private func recentKeys() -> Set<String> {
            let cutoff = date.addingTimeInterval(-48 * 3600)
            var keys: Set<String> = []
            for session in app.sessions where session.date >= cutoff && session.date <= date {
                if let key = session.poseKey, !key.isEmpty { keys.insert(key) }
                for key in session.poseKeys ?? [] where !key.isEmpty { keys.insert(key) }
            }
            return keys
        }

        private func freshnessShuffled(_ rawKeys: [String], recent: Set<String>, rng: inout SeededGenerator) -> [String] {
            var unique: [String] = []
            var localSeen: Set<String> = []
            for key in rawKeys where available[key] != nil && localSeen.insert(key).inserted {
                unique.append(key)
            }
            var fresh = unique.filter { !recent.contains($0) }
            var stale = unique.filter { recent.contains($0) }
            fresh.shuffle(using: &rng)
            stale.shuffle(using: &rng)
            return fresh + stale
        }

        private mutating func pickFirst(where predicate: (String) -> Bool, from pools: [[String]]) {
            for pool in pools {
                if let match = pool.first(where: { !seen.contains($0) && predicate($0) }) {
                    appendUnique(match)
                    return
                }
            }
        }

        private mutating func fillQuota(from pool: [String], target: Int, limit: Int) {
            let poolSet = Set(pool)
            var current = picked.filter { poolSet.contains($0) }.count
            for key in pool where current < target && picked.count < limit {
                if appendUnique(key) { current += 1 }
            }
        }

        @discardableResult
        private mutating func appendUnique(_ key: String) -> Bool {
            guard seen.insert(key).inserted else { return false }
            picked.append(key)
            return true
        }
    }
}

// MARK: - Deterministic RNG

/// Tiny SplitMix64 generator so daily plan rotation is reproducible.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
