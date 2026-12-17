import Foundation
import SwiftData
internal import SwiftUI

// MARK: - Flow Goal

/// High-level practice intention used by `FlowBuilderEngine` to rank poses and select complementary pranayama.
enum FlowGoal: String, CaseIterable, Identifiable, Codable, Sendable {
    case mobility, strength, flexibility, balance, stressRelief, energy, sleep

    private struct GoalMetadata { let symbol: String; let title: String; let subtitle: String }

    var id: String { rawValue }
    var titleKey: String { "builder.goal.\(rawValue)" }
    var subtitleKey: String { "builder.goal.\(rawValue).subtitle" }
    var symbolName: String { Self.metadata[self]?.symbol ?? "figure.mind.and.body" }

    var localizedTitle: String {
        let resolved = L(titleKey)
        return resolved != titleKey ? resolved : (Self.metadata[self]?.title ?? rawValue)
    }

    var localizedSubtitle: String {
        let resolved = L(subtitleKey)
        return resolved != subtitleKey ? resolved : (Self.metadata[self]?.subtitle ?? "")
    }

    private static let metadata: [FlowGoal: GoalMetadata] = [
        .mobility: GoalMetadata(symbol: "figure.walk.motion", title: "Mobility", subtitle: "Unlock joints and ease stiffness"),
        .strength: GoalMetadata(symbol: "bolt.fill", title: "Strength", subtitle: "Build core stability and muscular endurance"),
        .flexibility: GoalMetadata(symbol: "figure.cooldown", title: "Flexibility", subtitle: "Lengthen tight muscles with steady breath"),
        .balance: GoalMetadata(symbol: "scalemass.fill", title: "Balance", subtitle: "Sharpen posture, focus, and single-leg control"),
        .stressRelief: GoalMetadata(symbol: "leaf.fill", title: "Stress Relief", subtitle: "Down-regulate the nervous system and unwind"),
        .energy: GoalMetadata(symbol: "sun.max.fill", title: "Energy", subtitle: "Awaken circulation and upright vitality"),
        .sleep: GoalMetadata(symbol: "moon.stars.fill", title: "Deep Sleep", subtitle: "Slow floor sequence to prepare for rest")
    ]
}

// MARK: - Flow Builder Request

/// User parameters defining a deterministic or AI-assisted custom flow.
struct FlowBuilderRequest: Equatable, Codable, Sendable {
    var goal: FlowGoal
    var focusZones: Set<BodyFocusZone>
    var level: Int
    var durationMinutes: Int
    var includeBreathing: Bool
    var customTitle: String?

    init(
        goal: FlowGoal, focusZones: Set<BodyFocusZone> = [], level: Int = 1,
        durationMinutes: Int = 15, includeBreathing: Bool = true, customTitle: String? = nil
    ) {
        self.goal = goal
        self.focusZones = focusZones
        self.level = min(3, max(1, level))
        self.durationMinutes = min(45, max(5, durationMinutes))
        self.includeBreathing = includeBreathing
        self.customTitle = customTitle
    }

    var clampedLevel: Int { min(3, max(1, level)) }
    var clampedDurationMinutes: Int { min(45, max(5, durationMinutes)) }
}

// MARK: - Generated Flow Plan

/// A generated custom yoga sequence backed by stable pose and breath keys, ready for `GuidedSessionView` or SwiftData.
struct GeneratedFlowPlan: Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let rationale: String
    let poseKeys: [String]
    let breathPatternKey: String?
    let estimatedMinutes: Int
    let isAIGenerated: Bool

    init(
        id: UUID = UUID(), title: String, rationale: String, poseKeys: [String],
        breathPatternKey: String?, estimatedMinutes: Int, isAIGenerated: Bool = false
    ) {
        self.id = id
        self.title = title
        self.rationale = rationale
        self.poseKeys = poseKeys
        self.breathPatternKey = breathPatternKey
        self.estimatedMinutes = estimatedMinutes
        self.isAIGenerated = isAIGenerated
    }

    /// Resolves `poseKeys` against `YogaLibrary.poses` while preserving sequence order.
    var poses: [YogaPose] {
        poseKeys.compactMap { FlowBuilderEngine.posesByKey[$0] }
    }

    /// Resolves `breathPatternKey` against `YogaLibrary.breathPatterns`, if present.
    var breathPattern: BreathPattern? {
        guard let breathPatternKey else { return nil }
        return YogaLibrary.breathPatterns.first { $0.titleKey == breathPatternKey }
    }

    var totalMinutes: Int { estimatedMinutes }

    /// Converts this flow into a `DailyPlan` directly compatible with `GuidedSessionView(plan:)`.
    func toDailyPlan() -> DailyPlan {
        let resolvedPoses = poses
        let resolvedBreath = breathPattern
        let primaryZone = resolvedPoses.first?.focusZones.sorted(by: { $0.rawValue < $1.rawValue }).first
        let focusText = primaryZone.map { FlowBuilderEngine.focusZoneLabel($0) } ?? title

        var chips: [String] = [L("%lld min", totalMinutes), L("%lld poses", resolvedPoses.count)]
        if let resolvedBreath { chips.append(resolvedBreath.title) }
        if isAIGenerated { chips.append(L("AI")) }

        return DailyPlan(
            title: title, focusLabel: focusText, poses: resolvedPoses, breath: resolvedBreath,
            totalMinutes: totalMinutes, rationaleChips: chips, isEaseBack: false,
            intensity: inferredIntensity(for: resolvedPoses), gradient: resolvedPoses.first?.gradient ?? [.mint, .teal]
        )
    }

    func makeSwiftDataModel() -> CustomFlowModel {
        CustomFlowModel(
            flowId: id, title: title, poseKeys: poseKeys,
            breathKey: breathPatternKey, totalMinutes: estimatedMinutes, isAIGenerated: isAIGenerated
        )
    }

    static func fromSwiftDataModel(_ model: CustomFlowModel) -> GeneratedFlowPlan {
        GeneratedFlowPlan(
            id: model.flowId, title: model.title,
            rationale: FlowBuilderEngine.savedFlowRationale(poseCount: model.poseKeys.count, minutes: model.totalMinutes),
            poseKeys: model.poseKeys, breathPatternKey: model.breathKey,
            estimatedMinutes: model.totalMinutes, isAIGenerated: model.isAIGenerated
        )
    }

    private func inferredIntensity(for resolvedPoses: [YogaPose]) -> PracticeIntensity {
        guard !resolvedPoses.isEmpty else { return .balanced }
        let restorativeCount = resolvedPoses.filter { $0.category == .restorative }.count
        if restorativeCount * 2 >= resolvedPoses.count { return .restore }
        let avgLevel = Double(resolvedPoses.reduce(0) { $0 + $1.level }) / Double(resolvedPoses.count)
        return avgLevel >= 1.8 ? .energize : .balanced
    }
}

// MARK: - Flow Builder Engine

/// Deterministic offline flow generator that scores poses by goal and target body zones, assembles a physiological arc, and pairs breathwork.
enum FlowBuilderEngine {
    static let posesByKey: [String: YogaPose] = Dictionary(uniqueKeysWithValues: YogaLibrary.poses.map { ($0.key, $0) })

    private struct RankedPose { let pose: YogaPose; let score: Int; let libraryIndex: Int }
    private struct ArcAllocation { let warmupTarget: Int; let mainTarget: Int; let peakTarget: Int; let cooldownTarget: Int }

    private static let closingSoftnessRank: [String: Int] = [
        "corpse": 4, "legs_up_wall": 3, "balasana": 2, "happy_baby": 1
    ]

    private static let categoryWeights: [FlowGoal: [PoseCategory: Int]] = [
        .mobility: [.flexibility: 16, .restorative: 10, .balance: 6, .strength: 4],
        .strength: [.strength: 20, .balance: 10, .flexibility: 4, .restorative: 1],
        .flexibility: [.flexibility: 20, .restorative: 8, .balance: 4, .strength: 3],
        .balance: [.balance: 20, .strength: 10, .flexibility: 5, .restorative: 2],
        .stressRelief: [.restorative: 20, .flexibility: 8, .balance: 4, .strength: 1],
        .energy: [.strength: 16, .balance: 12, .flexibility: 8, .restorative: 1],
        .sleep: [.restorative: 22, .flexibility: 7, .balance: 2, .strength: 0]
    ]

    private static let goalPreferredZones: [FlowGoal: Set<BodyFocusZone>] = [
        .mobility: [.back, .hips, .shoulders, .neck, .hamstrings],
        .strength: [.core, .hips, .shoulders],
        .flexibility: [.hamstrings, .hips, .back, .shoulders],
        .balance: [.core, .hips, .calm],
        .stressRelief: [.calm, .neck, .shoulders, .back],
        .energy: [.core, .shoulders, .back, .hips],
        .sleep: [.calm, .hips, .back, .hamstrings]
    ]

    private static let zoneFallbacks: [BodyFocusZone: String] = [
        .back: "Back", .neck: "Neck", .hips: "Hips", .shoulders: "Shoulders",
        .core: "Core", .hamstrings: "Hamstrings", .calm: "Calm"
    ]

    static func build(request: FlowBuilderRequest) -> GeneratedFlowPlan {
        let candidates = YogaLibrary.poses(forLevel: request.clampedLevel)
        let libraryIndices = Dictionary(uniqueKeysWithValues: YogaLibrary.poses.enumerated().map { ($0.element.key, $0.offset) })
        let ranked = candidates.map { pose in
            RankedPose(pose: pose, score: score(pose: pose, request: request), libraryIndex: libraryIndices[pose.key] ?? 0)
        }

        let breathKey = request.includeBreathing ? recommendedBreathKey(for: request.goal) : nil
        let breathSeconds = estimatedBreathSeconds(forKey: breathKey)
        let targetPoseSeconds = max(180, request.clampedDurationMinutes * 60 - breathSeconds)
        let selectedPoses = assembleArc(
            ranked: ranked, durationMinutes: request.clampedDurationMinutes, targetPoseSeconds: targetPoseSeconds, goal: request.goal
        )

        let totalPoseSeconds = selectedPoses.reduce(0) { $0 + guidedSeconds(for: $1) }
        let estimatedMinutes = min(45, max(5, Int((Double(totalPoseSeconds + breathSeconds) / 60.0).rounded())))

        return GeneratedFlowPlan(
            title: resolvedTitle(for: request),
            rationale: buildRationale(request: request, poseCount: selectedPoses.count, breathKey: breathKey),
            poseKeys: selectedPoses.map(\.key),
            breathPatternKey: breathKey,
            estimatedMinutes: estimatedMinutes,
            isAIGenerated: false
        )
    }

    static func fromCloudResponse(
        title: String, rationale: String, poseKeys: [String], breathKey: String?, request: FlowBuilderRequest
    ) -> GeneratedFlowPlan {
        var seen: Set<String> = []
        var sanitizedKeys: [String] = []
        for rawKey in poseKeys {
            let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, posesByKey[trimmed] != nil, seen.insert(trimmed).inserted else { continue }
            sanitizedKeys.append(trimmed)
        }
        guard sanitizedKeys.count >= 3 else { return build(request: request) }

        let validBreathKeys = Set(YogaLibrary.breathPatterns.map(\.titleKey))
        let resolvedBreathKey: String?
        if request.includeBreathing, let breathKey {
            let trimmedBreath = breathKey.trimmingCharacters(in: .whitespacesAndNewlines)
            resolvedBreathKey = validBreathKeys.contains(trimmedBreath) ? trimmedBreath : nil
        } else {
            resolvedBreathKey = nil
        }

        let poseSeconds = sanitizedKeys.compactMap { posesByKey[$0] }.reduce(0) { $0 + guidedSeconds(for: $1) }
        let breathSeconds = estimatedBreathSeconds(forKey: resolvedBreathKey)
        let estimatedMinutes = min(45, max(5, Int((Double(poseSeconds + breathSeconds) / 60.0).rounded())))
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanRationale = rationale.trimmingCharacters(in: .whitespacesAndNewlines)

        return GeneratedFlowPlan(
            title: cleanTitle.isEmpty ? resolvedTitle(for: request) : cleanTitle,
            rationale: cleanRationale.isEmpty ? buildRationale(request: request, poseCount: sanitizedKeys.count, breathKey: resolvedBreathKey) : cleanRationale,
            poseKeys: sanitizedKeys,
            breathPatternKey: resolvedBreathKey,
            estimatedMinutes: estimatedMinutes,
            isAIGenerated: true
        )
    }

    static func recommendedBreathKey(for goal: FlowGoal) -> String {
        switch goal {
        case .sleep, .stressRelief: return validBreathKey("breath.relax_478", fallback: "breath.deep")
        case .energy, .strength: return validBreathKey("breath.fire", fallback: "breath.box")
        case .balance, .mobility, .flexibility: return validBreathKey("breath.coherent", fallback: "breath.alternate")
        }
    }

    static func focusZoneLabel(_ zone: BodyFocusZone) -> String {
        let key = "builder.zone.\(zone.rawValue)"
        let resolved = L(key)
        return resolved != key ? resolved : (zoneFallbacks[zone] ?? zone.rawValue.capitalized)
    }

    static func savedFlowRationale(poseCount: Int, minutes: Int) -> String {
        L("Saved %lld-minute flow featuring %lld structured poses.", minutes, poseCount)
    }

    private static func score(pose: YogaPose, request: FlowBuilderRequest) -> Int {
        var total = categoryWeights[request.goal]?[pose.category] ?? 0
        total += pose.focusZones.intersection(goalPreferredZones[request.goal] ?? []).count * 8
        if !request.focusZones.isEmpty {
            let overlapCount = pose.focusZones.intersection(request.focusZones).count
            total += overlapCount * 28 + (overlapCount >= 2 ? 12 : 0)
        }
        if pose.level == request.clampedLevel { total += 4 }
        return total
    }

    private static func validBreathKey(_ preferred: String, fallback: String) -> String {
        let available = Set(YogaLibrary.breathPatterns.map(\.titleKey))
        if available.contains(preferred) { return preferred }
        if available.contains(fallback) { return fallback }
        return YogaLibrary.breathPatterns.first?.titleKey ?? preferred
    }

    private static func assembleArc(ranked: [RankedPose], durationMinutes: Int, targetPoseSeconds: Int, goal: FlowGoal) -> [YogaPose] {
        let sorted = ranked.sorted(by: deterministicSort)
        let warmups = sorted.filter { $0.pose.arcPhase == .warmup }
        let mains = sorted.filter { $0.pose.arcPhase == .main }
        let peaks = sorted.filter { $0.pose.arcPhase == .peak }
        let cooldowns = sorted.filter { $0.pose.arcPhase == .cooldown }
        let alloc = allocation(for: durationMinutes, hasPeaks: !peaks.isEmpty)

        var chosen: [RankedPose] = []
        var usedKeys: Set<String> = []
        var accumulatedSeconds = 0

        func addPose(_ item: RankedPose) {
            guard usedKeys.insert(item.pose.key).inserted else { return }
            chosen.append(item)
            accumulatedSeconds += guidedSeconds(for: item.pose)
        }

        warmups.prefix(alloc.warmupTarget).forEach(addPose)
        mains.prefix(alloc.mainTarget).forEach(addPose)
        peaks.prefix(alloc.peakTarget).forEach(addPose)
        selectCooldowns(from: cooldowns, count: alloc.cooldownTarget, goal: goal, usedKeys: usedKeys).forEach(addPose)
        for item in sorted where chosen.count < 3 { addPose(item) }
        fillRemainingBudget(sorted: sorted, targetPoseSeconds: targetPoseSeconds, chosen: &chosen, usedKeys: &usedKeys, accumulatedSeconds: &accumulatedSeconds)
        return orderByArc(chosen).map(\.pose)
    }

    private static func fillRemainingBudget(
        sorted: [RankedPose], targetPoseSeconds: Int, chosen: inout [RankedPose], usedKeys: inout Set<String>, accumulatedSeconds: inout Int
    ) {
        let fillOrder: [FlowArcPhase] = [.main, .warmup, .cooldown, .peak]
        var phaseCursor = 0
        while accumulatedSeconds < targetPoseSeconds && chosen.count < sorted.count {
            var addedInPass = false
            for offset in 0..<fillOrder.count {
                let phase = fillOrder[(phaseCursor + offset) % fillOrder.count]
                if let next = sorted.first(where: { $0.pose.arcPhase == phase && !usedKeys.contains($0.pose.key) }) {
                    usedKeys.insert(next.pose.key)
                    chosen.append(next)
                    accumulatedSeconds += guidedSeconds(for: next.pose)
                    phaseCursor = (phaseCursor + offset + 1) % fillOrder.count
                    addedInPass = true
                    break
                }
            }
            if !addedInPass { break }
        }
    }

    private static func selectCooldowns(from cooldowns: [RankedPose], count: Int, goal: FlowGoal, usedKeys: Set<String>) -> [RankedPose] {
        let unused = cooldowns.filter { !usedKeys.contains($0.pose.key) }
        guard !unused.isEmpty, count > 0 else { return [] }
        var picks = Array(unused.prefix(count))
        let hasSoftClosing = picks.contains { closingSoftnessRank[$0.pose.key] != nil }
        if !hasSoftClosing, goal == .sleep || goal == .stressRelief || count >= 2,
           let softPose = unused.first(where: { closingSoftnessRank[$0.pose.key] != nil }) {
            picks[picks.count - 1] = softPose
        }
        return picks
    }

    private static func orderByArc(_ items: [RankedPose]) -> [RankedPose] {
        let warmups = items.filter { $0.pose.arcPhase == .warmup }.sorted(by: deterministicSort)
        let mains = items.filter { $0.pose.arcPhase == .main }.sorted(by: deterministicSort)
        let peaks = items.filter { $0.pose.arcPhase == .peak }.sorted(by: deterministicSort)
        let cooldowns = items.filter { $0.pose.arcPhase == .cooldown }.sorted { lhs, rhs in
            let lhsSoft = closingSoftnessRank[lhs.pose.key] ?? 0
            let rhsSoft = closingSoftnessRank[rhs.pose.key] ?? 0
            if lhsSoft != rhsSoft { return lhsSoft < rhsSoft }
            return deterministicSort(lhs, rhs)
        }
        return warmups + mains + peaks + cooldowns
    }

    private static func allocation(for durationMinutes: Int, hasPeaks: Bool) -> ArcAllocation {
        switch durationMinutes {
        case ...7: return ArcAllocation(warmupTarget: 1, mainTarget: 1, peakTarget: 0, cooldownTarget: 1)
        case 8...12: return ArcAllocation(warmupTarget: 1, mainTarget: hasPeaks ? 2 : 3, peakTarget: hasPeaks ? 1 : 0, cooldownTarget: 1)
        case 13...22: return ArcAllocation(warmupTarget: 2, mainTarget: hasPeaks ? 3 : 4, peakTarget: hasPeaks ? 1 : 0, cooldownTarget: 2)
        default: return ArcAllocation(warmupTarget: 2, mainTarget: hasPeaks ? 4 : 5, peakTarget: hasPeaks ? 2 : 0, cooldownTarget: 2)
        }
    }

    private static func deterministicSort(_ lhs: RankedPose, _ rhs: RankedPose) -> Bool {
        lhs.score != rhs.score ? lhs.score > rhs.score : lhs.libraryIndex < rhs.libraryIndex
    }

    private static func guidedSeconds(for pose: YogaPose) -> Int { max(60, pose.holdSeconds * 2 + 30) }

    private static func estimatedBreathSeconds(forKey key: String?) -> Int {
        guard let key, let pattern = YogaLibrary.breathPatterns.first(where: { $0.titleKey == key }) else { return 0 }
        return Int(((pattern.inhale + pattern.hold + pattern.exhale) * Double(pattern.rounds)).rounded())
    }

    private static func resolvedTitle(for request: FlowBuilderRequest) -> String {
        if let custom = request.customTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty { return custom }
        let sortedZones = request.focusZones.sorted(by: { $0.rawValue < $1.rawValue }).prefix(2)
        if !sortedZones.isEmpty {
            let zoneNames = sortedZones.map { focusZoneLabel($0) }.joined(separator: L("builder.zone_separator"))
            return L("builder.title.zones_goal", request.goal.localizedTitle, zoneNames)
        }
        return L("%lld-Min %@", request.clampedDurationMinutes, request.goal.localizedTitle)
    }

    private static func buildRationale(request: FlowBuilderRequest, poseCount: Int, breathKey: String?) -> String {
        let zones = request.focusZones.sorted(by: { $0.rawValue < $1.rawValue }).map { focusZoneLabel($0) }
        let focusSummary = zones.isEmpty ? L("full-body balance") : zones.joined(separator: ", ")
        let breathText = breathKey.flatMap { key in YogaLibrary.breathPatterns.first(where: { $0.titleKey == key }) }
            .map { " " + L("Paired with %@.", $0.title != $0.titleKey ? $0.title : $0.titleKey) } ?? ""
        let summary = L(
            "Level %lld %@ arc of %lld poses focusing on %@.",
            request.clampedLevel,
            request.goal.localizedTitle.lowercased(),
            poseCount,
            focusSummary
        )
        return summary + breathText
    }
}
