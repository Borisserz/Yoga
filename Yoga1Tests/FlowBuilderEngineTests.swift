import SwiftData
import XCTest
@testable import Yoga1

final class FlowBuilderEngineTests: XCTestCase {

    @MainActor
    func testBuildIsDeterministicForIdenticalRequests() {
        let request = FlowBuilderRequest(goal: .mobility, focusZones: [.neck, .back, .shoulders], level: 2, durationMinutes: 15, includeBreathing: true)
        let plan1 = FlowBuilderEngine.build(request: request)
        let plan2 = FlowBuilderEngine.build(request: request)

        XCTAssertEqual(plan1.poseKeys, plan2.poseKeys)
        XCTAssertEqual(plan1.breathPatternKey, plan2.breathPatternKey)
        XCTAssertEqual(plan1.estimatedMinutes, plan2.estimatedMinutes)
        XCTAssertEqual(plan1.title, plan2.title)
        XCTAssertEqual(plan1.rationale, plan2.rationale)
        XCTAssertFalse(plan1.isAIGenerated)
    }

    @MainActor
    func testLevelGatingExcludesHigherLevelPoses() {
        let level1Plan = FlowBuilderEngine.build(
            request: FlowBuilderRequest(goal: .strength, focusZones: [.core, .hips], level: 1, durationMinutes: 45, includeBreathing: false)
        )
        let forbiddenForLevel1: Set<String> = [
            "bakasana", "camel", "half_moon", "pigeon", "lizard_lunge",
            "boat", "plank", "seated_forward_bend", "seated_twist", "triangle", "utkatasana"
        ]
        XCTAssertTrue(level1Plan.poses.allSatisfy { $0.level <= 1 })
        XCTAssertTrue(Set(level1Plan.poseKeys).isDisjoint(with: forbiddenForLevel1))

        let level2Plan = FlowBuilderEngine.build(
            request: FlowBuilderRequest(goal: .balance, focusZones: [.hips, .core], level: 2, durationMinutes: 45, includeBreathing: true)
        )
        let forbiddenForLevel2: Set<String> = ["bakasana", "camel", "half_moon", "pigeon"]
        XCTAssertTrue(level2Plan.poses.allSatisfy { $0.level <= 2 })
        XCTAssertTrue(Set(level2Plan.poseKeys).isDisjoint(with: forbiddenForLevel2))
    }

    @MainActor
    func testPhysiologicalArcOrderingAndUniquePoseKeys() {
        for goal in FlowGoal.allCases {
            let plan = FlowBuilderEngine.build(
                request: FlowBuilderRequest(goal: goal, focusZones: [.hips, .back], level: 3, durationMinutes: 20, includeBreathing: true)
            )
            let poses = plan.poses
            XCTAssertEqual(Set(plan.poseKeys).count, plan.poseKeys.count, "Duplicate pose keys for \(goal)")
            XCTAssertEqual(poses.count, plan.poseKeys.count)

            let phases = poses.map(\.arcPhase)
            if let lastWarmup = phases.lastIndex(of: .warmup), let firstMain = phases.firstIndex(of: .main) {
                XCTAssertLessThan(lastWarmup, firstMain, "Warmup must precede main for \(goal)")
            }
            if let lastMain = phases.lastIndex(of: .main), let firstPeak = phases.firstIndex(of: .peak) {
                XCTAssertLessThan(lastMain, firstPeak, "Main must precede peak for \(goal)")
            }
            if let lastPeak = phases.lastIndex(of: .peak), let firstCooldown = phases.firstIndex(of: .cooldown) {
                XCTAssertLessThan(lastPeak, firstCooldown, "Peak must precede cooldown for \(goal)")
            }
            if let lastWarmup = phases.lastIndex(of: .warmup), let firstCooldown = phases.firstIndex(of: .cooldown) {
                XCTAssertLessThan(lastWarmup, firstCooldown, "Warmup must precede cooldown for \(goal)")
            }
        }
    }

    @MainActor
    func testSleepAndStressReliefEndOnSoftRestorativeClosingPose() throws {
        let softClosers: Set<String> = ["corpse", "legs_up_wall", "balasana", "happy_baby"]
        for goal in [FlowGoal.sleep, FlowGoal.stressRelief] {
            let plan = FlowBuilderEngine.build(
                request: FlowBuilderRequest(goal: goal, focusZones: [.calm], level: 1, durationMinutes: 15, includeBreathing: true)
            )
            let lastKey = try XCTUnwrap(plan.poseKeys.last)
            XCTAssertTrue(softClosers.contains(lastKey), "Expected soft closing pose for \(goal), got \(lastKey)")
        }
    }

    @MainActor
    func testFocusZonesOfficeResetPrioritizesNeckAndBackMobility() {
        let plan = FlowBuilderEngine.build(
            request: FlowBuilderRequest(goal: .mobility, focusZones: [.neck, .back], level: 1, durationMinutes: 15, includeBreathing: true)
        )
        let neckOrBackCount = plan.poses.filter { !$0.focusZones.isDisjoint(with: [.neck, .back]) }.count

        XCTAssertTrue(plan.poseKeys.contains("cat_cow"))
        XCTAssertTrue(plan.poseKeys.contains("thread_the_needle"))
        XCTAssertGreaterThanOrEqual(neckOrBackCount * 2, plan.poses.count)
    }

    @MainActor
    func testDurationBoundsAndProportionalScaling() {
        let tooShort = FlowBuilderEngine.build(request: FlowBuilderRequest(goal: .mobility, level: 2, durationMinutes: 1, includeBreathing: false))
        let medium = FlowBuilderEngine.build(request: FlowBuilderRequest(goal: .mobility, level: 2, durationMinutes: 15, includeBreathing: false))
        let long = FlowBuilderEngine.build(request: FlowBuilderRequest(goal: .mobility, level: 2, durationMinutes: 30, includeBreathing: false))
        let tooLong = FlowBuilderEngine.build(request: FlowBuilderRequest(goal: .mobility, level: 2, durationMinutes: 120, includeBreathing: false))

        XCTAssertGreaterThanOrEqual(tooShort.poseKeys.count, 3)
        XCTAssertGreaterThanOrEqual(tooShort.estimatedMinutes, 5)
        XCTAssertLessThan(tooShort.poseKeys.count, medium.poseKeys.count)
        XCTAssertLessThan(medium.poseKeys.count, long.poseKeys.count)
        XCTAssertLessThanOrEqual(tooLong.estimatedMinutes, 45)
        XCTAssertEqual(Set(tooLong.poseKeys).count, tooLong.poseKeys.count)
    }

    @MainActor
    func testCustomTitleOverridesDefaultTitle() {
        let titled = FlowBuilderEngine.build(
            request: FlowBuilderRequest(goal: .energy, durationMinutes: 10, includeBreathing: true, customTitle: "  Desk Recharge  ")
        )
        XCTAssertEqual(titled.title, "Desk Recharge")

        let blankTitled = FlowBuilderEngine.build(
            request: FlowBuilderRequest(goal: .energy, durationMinutes: 10, includeBreathing: true, customTitle: "   ")
        )
        XCTAssertFalse(blankTitled.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    @MainActor
    func testIncludeBreathingSelectsGoalMatchedPatternOrNil() throws {
        let withoutBreath = FlowBuilderEngine.build(request: FlowBuilderRequest(goal: .sleep, durationMinutes: 10, includeBreathing: false))
        XCTAssertNil(withoutBreath.breathPatternKey)
        XCTAssertNil(withoutBreath.breathPattern)

        let expectedByGoal: [FlowGoal: Set<String>] = [
            .sleep: ["breath.relax_478", "breath.deep"],
            .stressRelief: ["breath.relax_478", "breath.deep"],
            .energy: ["breath.fire", "breath.box"],
            .strength: ["breath.fire", "breath.box"],
            .balance: ["breath.coherent", "breath.alternate"],
            .mobility: ["breath.coherent", "breath.alternate"],
            .flexibility: ["breath.coherent", "breath.alternate"]
        ]

        for (goal, allowedKeys) in expectedByGoal {
            let plan = FlowBuilderEngine.build(request: FlowBuilderRequest(goal: goal, durationMinutes: 10, includeBreathing: true))
            let breathKey = try XCTUnwrap(plan.breathPatternKey)
            XCTAssertTrue(allowedKeys.contains(breathKey), "Unexpected breath \(breathKey) for \(goal)")
            XCTAssertNotNil(plan.breathPattern)
        }
    }

    @MainActor
    func testFromCloudResponseSanitizesKeysAndFallsBackWhenTooFewSurvive() {
        let request = FlowBuilderRequest(goal: .flexibility, focusZones: [.hips, .back], level: 2, durationMinutes: 15, includeBreathing: true)

        let sanitized = FlowBuilderEngine.fromCloudResponse(
            title: "AI Hip Flow",
            rationale: "Focused on deep hip opening.",
            poseKeys: ["cat_cow", "hallucinated_pose", "low_lunge", "cat_cow", "pigeon", "fake_pose_2"],
            breathKey: "breath.coherent",
            request: request
        )
        XCTAssertTrue(sanitized.isAIGenerated)
        XCTAssertEqual(sanitized.poseKeys, ["cat_cow", "low_lunge", "pigeon"])
        XCTAssertEqual(sanitized.breathPatternKey, "breath.coherent")

        let invalidBreath = FlowBuilderEngine.fromCloudResponse(
            title: "AI Flow",
            rationale: "Test",
            poseKeys: ["cat_cow", "bridge", "balasana"],
            breathKey: "breath.hallucinated",
            request: request
        )
        XCTAssertNil(invalidBreath.breathPatternKey)

        let fallback = FlowBuilderEngine.fromCloudResponse(
            title: "Broken AI Flow",
            rationale: "Should fall back.",
            poseKeys: ["cat_cow", "not_a_pose", "cat_cow", "also_fake"],
            breathKey: "breath.coherent",
            request: request
        )
        let localBaseline = FlowBuilderEngine.build(request: request)
        XCTAssertFalse(fallback.isAIGenerated)
        XCTAssertEqual(fallback.poseKeys, localBaseline.poseKeys)
        XCTAssertEqual(fallback.breathPatternKey, localBaseline.breathPatternKey)

        let noBreathRequest = FlowBuilderRequest(goal: .flexibility, focusZones: [.hips], level: 2, durationMinutes: 15, includeBreathing: false)
        let ignoredBreath = FlowBuilderEngine.fromCloudResponse(
            title: "   ",
            rationale: "\n  ",
            poseKeys: ["cat_cow", "bridge", "balasana"],
            breathKey: "breath.coherent",
            request: noBreathRequest
        )
        XCTAssertTrue(ignoredBreath.isAIGenerated)
        XCTAssertNil(ignoredBreath.breathPatternKey)
        XCTAssertFalse(ignoredBreath.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertFalse(ignoredBreath.rationale.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    @MainActor
    func testSwiftDataCustomFlowRoundTripAndDailyPlanConversion() throws {
        let container = try YogaModelContainer.makeContainer(inMemory: true)
        let context = container.mainContext

        let original = FlowBuilderEngine.build(
            request: FlowBuilderRequest(
                goal: .stressRelief,
                focusZones: [.neck, .shoulders],
                level: 1,
                durationMinutes: 15,
                includeBreathing: true,
                customTitle: "Evening Unwind"
            )
        )

        context.insert(original.makeSwiftDataModel())
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<CustomFlowModel>())
        XCTAssertEqual(fetched.count, 1)

        let persistedModel = try XCTUnwrap(fetched.first)
        let restored = GeneratedFlowPlan.fromSwiftDataModel(persistedModel)

        XCTAssertEqual(restored.id, original.id)
        XCTAssertEqual(restored.title, original.title)
        XCTAssertEqual(restored.poseKeys, original.poseKeys)
        XCTAssertEqual(restored.breathPatternKey, original.breathPatternKey)
        XCTAssertEqual(restored.estimatedMinutes, original.estimatedMinutes)
        XCTAssertEqual(restored.totalMinutes, original.totalMinutes)
        XCTAssertEqual(restored.isAIGenerated, original.isAIGenerated)
        XCTAssertEqual(restored.poses.map(\.key), original.poses.map(\.key))
        XCTAssertEqual(restored.breathPattern?.titleKey, original.breathPattern?.titleKey)

        let dailyPlan = restored.toDailyPlan()
        XCTAssertEqual(dailyPlan.title, original.title)
        XCTAssertEqual(dailyPlan.poses.map(\.key), original.poseKeys)
        XCTAssertEqual(dailyPlan.breath?.titleKey, original.breathPatternKey)
        XCTAssertEqual(dailyPlan.totalMinutes, original.totalMinutes)
        XCTAssertFalse(dailyPlan.focusLabel.isEmpty)
        XCTAssertFalse(dailyPlan.rationaleChips.isEmpty)
        XCTAssertFalse(dailyPlan.gradient.isEmpty)

        context.delete(persistedModel)
        try context.save()
        XCTAssertTrue(try context.fetch(FetchDescriptor<CustomFlowModel>()).isEmpty)
    }
}
