import UIKit
import XCTest
@testable import Yoga1

final class AssetCatalogIntegrityTests: XCTestCase {

    private static let bundledAnimatedPosePairs: Set<String> = [
        "balasana",
        "bridge",
        "cat_cow",
        "cobra",
        "corpse",
        "downward_dog",
        "tadasana",
        "vrksasana",
        "warrior_i",
        "warrior_ii",
        "boat",
        "plank",
        "seated_forward_bend",
        "seated_twist",
        "triangle"
    ]

    private static let bundledSingleFrameOnes: Set<String> = [
        "utkatasana_1",
        "half_moon_1"
    ]

    private static let bundledWave4PoseKeys: Set<String> = [
        "thread_the_needle",
        "puppy_pose",
        "lizard_lunge",
        "malasana",
        "happy_baby",
        "supine_twist",
        "legs_up_wall",
        "neck_release",
        "seated_side_stretch",
        "low_lunge",
        "sphinx",
        "standing_forward_fold",
        "butterfly",
        "side_plank",
        "warrior_iii",
        "bow_pose",
        "wide_legged_fold",
        "eagle_pose"
    ]

    private static let deferredWave4PoseKeys: Set<String> = []

    @MainActor
    private static var bundledAchievementAssetNames: Set<String> {
        Set(AchievementDefinition.allAchievements.map { $0.id.replacingOccurrences(of: ".", with: "_") })
    }

    @MainActor
    private static var bundledMeditationAssets: Set<String> {
        Set(MeditationCategory.allCases.map { "med_cat_\($0.rawValue)" })
    }

    @MainActor
    private static var fallbackCategoryAssetNames: [String] {
        PoseCategory.allCases.map { "category_\($0.rawValue)" }
    }

    @MainActor
    private static var deferredPostQuotaAssets: [String] {
        let wave2DeferredPoseFrames = [
            "utkatasana_2",
            "bakasana_1", "bakasana_2",
            "camel_1", "camel_2",
            "half_moon_2",
            "pigeon_1", "pigeon_2"
        ]
        return wave2DeferredPoseFrames + deferredWave4PoseKeys.sorted()
    }

    @MainActor
    func testAll38PosesHaveBundledBaseImagesAudioGuidesAndCuratedWorkouts() {
        XCTAssertEqual(YogaLibrary.poses.count, 38)
        XCTAssertEqual(YogaLibrary.originalBundledPoseKeys.count, 20)
        XCTAssertEqual(YogaLibrary.wave4MobilityPoseKeys.count, 18)
        XCTAssertEqual(Self.bundledWave4PoseKeys.count, 18)
        XCTAssertEqual(Self.deferredWave4PoseKeys.count, 0)
        XCTAssertEqual(Self.bundledWave4PoseKeys.union(Self.deferredWave4PoseKeys), YogaLibrary.wave4MobilityPoseKeys)
        XCTAssertTrue(YogaLibrary.originalBundledPoseKeys.isDisjoint(with: YogaLibrary.wave4MobilityPoseKeys))
        XCTAssertEqual(
            YogaLibrary.originalBundledPoseKeys.union(YogaLibrary.wave4MobilityPoseKeys),
            Set(YogaLibrary.poses.map(\.key))
        )

        for pose in YogaLibrary.poses {
            XCTAssertFalse(pose.focusZones.isEmpty, "Missing focusZones for \(pose.key)")
            XCTAssertNotNil(YogaPoseAIContent.enData[pose.key], "Missing EN AI content for \(pose.key)")
            XCTAssertNotNil(YogaPoseAIContent.ruData[pose.key], "Missing RU AI content for \(pose.key)")
            XCTAssertNotEqual(pose.name, "pose.\(pose.key).name", "Missing localized name for \(pose.key)")
            XCTAssertNotNil(
                AudioResourceLocator.url(forResource: "voice_en_guide_\(pose.key)"),
                "Missing EN guide audio for \(pose.key)"
            )
            XCTAssertNotNil(
                AudioResourceLocator.url(forResource: "voice_ru_guide_\(pose.key)"),
                "Missing RU guide audio for \(pose.key)"
            )
        }

        XCTAssertEqual(CuratedWorkoutCatalog.all.count, 8)
        for workout in CuratedWorkoutCatalog.all {
            XCTAssertFalse(workout.poses.isEmpty, "Workout \(workout.id) must resolve poses")
        }

        for poseKey in YogaLibrary.originalBundledPoseKeys.union(Self.bundledWave4PoseKeys).sorted() {
            XCTAssertNotNil(UIImage(named: poseKey), "Missing base image for \(poseKey)")
        }
        for poseKey in Self.deferredWave4PoseKeys.sorted() {
            XCTAssertNil(UIImage(named: poseKey), "Deferred mobility pose \(poseKey) should use Dual Sanctuary fallback")
        }

        XCTAssertEqual(Self.bundledAnimatedPosePairs.count, 15)
        for poseKey in Self.bundledAnimatedPosePairs.sorted() {
            XCTAssertNotNil(UIImage(named: "\(poseKey)_1"), "Missing _1 frame for \(poseKey)")
            XCTAssertNotNil(UIImage(named: "\(poseKey)_2"), "Missing _2 frame for \(poseKey)")
        }
        for frameName in Self.bundledSingleFrameOnes.sorted() {
            XCTAssertNotNil(UIImage(named: frameName), "Missing \(frameName)")
        }
    }

    @MainActor
    func testAll6SanctuaryStagesCoversAndCategoryFallbacksExist() {
        XCTAssertEqual(SanctuaryStage.allCases.count, 6)
        for stage in SanctuaryStage.allCases {
            XCTAssertNotNil(UIImage(named: stage.assetName), "Missing \(stage.assetName)")
        }

        for cover in [
            "studio_hero", "program_adaptive", "program_flexibility", "program_strength", "program_calm",
            "program_morning", "program_desk_spine",
            "program_core_balance", "program_deep_sleep", "program_hip_unlock", "program_stress_detox",
            "scene_temple_rain", "scene_cedar_forest", "scene_tibetan_bowls",
            "scene_ocean_dusk", "scene_morning_birds", "scene_night_cosmos"
        ] {
            XCTAssertNotNil(UIImage(named: cover), "Missing \(cover)")
        }

        for medAsset in Self.bundledMeditationAssets.sorted() {
            XCTAssertNotNil(UIImage(named: medAsset), "Missing \(medAsset)")
        }

        for asset in [
            "breath_box", "breath_deep", "breath_fire",
            "breath_relax_478", "breath_coherent", "breath_alternate",
            "quest_1", "quest_2", "quest_3",
            "onb_welcome", "onb_goal", "onb_sanctuary", "onb_ready"
        ] {
            XCTAssertNotNil(UIImage(named: asset), "Missing \(asset)")
        }

        XCTAssertEqual(PoseCategory.allCases.count, 4)
        for categoryAsset in Self.fallbackCategoryAssetNames {
            XCTAssertNotNil(UIImage(named: categoryAsset), "Missing fallback category image \(categoryAsset)")
        }
    }

    @MainActor
    func testAchievementCatalogAndBundledMedalsIntegrity() {
        let achievements = AchievementDefinition.allAchievements
        XCTAssertEqual(achievements.count, 18)
        XCTAssertTrue(achievements.allSatisfy { !$0.id.lowercased().contains("vip") })

        XCTAssertTrue(Self.bundledAchievementAssetNames.contains("achievement_first_step"))
        for assetName in Self.bundledAchievementAssetNames.sorted() {
            XCTAssertNotNil(UIImage(named: assetName), "Missing bundled trophy badge \(assetName)")
        }

        XCTAssertNil(UIImage(named: "achievement_vip"), "Legacy VIP trophy asset should not exist")
    }

    func testCompiledAppIconExistsInMainBundle() throws {
        let bundleIcons = try XCTUnwrap(Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any])
        let primaryIcon = try XCTUnwrap(bundleIcons["CFBundlePrimaryIcon"] as? [String: Any])
        XCTAssertEqual(primaryIcon["CFBundleIconName"] as? String, "AppIcon")

        let iconFiles = try XCTUnwrap(primaryIcon["CFBundleIconFiles"] as? [String])
        XCTAssertFalse(iconFiles.isEmpty)
        XCTAssertTrue(iconFiles.contains { UIImage(named: $0) != nil }, "Expected compiled AppIcon image in main bundle")
    }

    @MainActor
    func testDeferredPostQuotaAssetManifestAndExpandedCatalogInvariants() throws {
        let deferred = Self.deferredPostQuotaAssets
        XCTAssertEqual(deferred.count, 8)
        XCTAssertEqual(Set(deferred).count, 8)

        XCTAssertEqual(MeditationCategory.allCases.count, 6)
        XCTAssertEqual(MeditationLibrary.all.count, 15)
        XCTAssertEqual(MeditationLibrary.all.filter(\.guided).count, 12)
        XCTAssertEqual(YogaLibrary.breathPatterns.count, 6)
        XCTAssertEqual(YogaLibrary.quests.count, 3)

        let coherent = try XCTUnwrap(YogaLibrary.breathPatterns.first { $0.titleKey == "breath.coherent" })
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.inhale, locale: Locale(identifier: "en_US")), "5.5")
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.inhale, locale: Locale(identifier: "ru_RU")), "5,5")
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.hold), "0")
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.exhale, locale: Locale(identifier: "en_US")), "5.5")
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.exhale, locale: Locale(identifier: "ru_RU")), "5,5")

        XCTAssertTrue(deferred.contains("bakasana_1"))
        XCTAssertNotNil(UIImage(named: "scene_night_cosmos"))
        XCTAssertNotNil(UIImage(named: "half_moon_1"))
        XCTAssertNotNil(UIImage(named: "breath_coherent"))
        XCTAssertNotNil(UIImage(named: "thread_the_needle"))
        XCTAssertNotNil(UIImage(named: "malasana"))
        for name in deferred {
            XCTAssertNil(UIImage(named: name), "Deferred asset \(name) should not be present yet")
        }
    }
}
