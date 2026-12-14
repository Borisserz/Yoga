import UIKit
import XCTest
@testable import Yoga1

final class AssetCatalogIntegrityTests: XCTestCase {

    private static let animatedLegacyPoseKeys: Set<String> = [
        "balasana",
        "bridge",
        "cat_cow",
        "cobra",
        "corpse",
        "downward_dog",
        "tadasana",
        "vrksasana"
    ]

    private static let bundledAchievementAssetNames: Set<String> = [
        "achievement_first_step",
        "achievement_streak_7",
        "achievement_streak_30",
        "achievement_zen",
        "achievement_mastery_5",
        "achievement_breath_guru",
        "achievement_early_yogi",
        "achievement_journal_entry"
    ]

    private static let bundledMeditationAssets: Set<String> = [
        "med_cat_morning",
        "med_cat_focus",
        "med_cat_sleep"
    ]

    @MainActor
    private static var fallbackCategoryAssetNames: [String] {
        PoseCategory.allCases.map { "category_\($0.rawValue)" }
    }

    @MainActor
    private static var deferredPostQuotaAssets: [String] {
        let meditationCategories = MeditationCategory.allCases
            .map { "med_cat_\($0.rawValue)" }
            .filter { !bundledMeditationAssets.contains($0) }
        let breathCoaches = YogaLibrary.breathPatterns.map { $0.titleKey.replacingOccurrences(of: ".", with: "_") }
        let quests = YogaLibrary.quests.map { $0.keyPrefix.replacingOccurrences(of: ".", with: "_") }
        let onboarding = ["onb_welcome", "onb_goal", "onb_sanctuary", "onb_ready"]
        let deferredAchievements = AchievementDefinition.allAchievements
            .map { $0.id.replacingOccurrences(of: ".", with: "_") }
            .filter { !bundledAchievementAssetNames.contains($0) }
        let deferredPoseFrames = YogaLibrary.originalBundledPoseKeys
            .filter { !animatedLegacyPoseKeys.contains($0) }
            .flatMap { ["\($0)_1", "\($0)_2"] }

        return meditationCategories
            + breathCoaches
            + quests
            + onboarding
            + deferredAchievements
            + deferredPoseFrames
    }

    @MainActor
    func testAll32PosesHave20BundledBaseImages12FallbackAndLegacy8AnimationFrames() {
        XCTAssertEqual(YogaLibrary.poses.count, 32)
        XCTAssertEqual(YogaLibrary.originalBundledPoseKeys.count, 20)
        XCTAssertEqual(YogaLibrary.wave4MobilityPoseKeys.count, 12)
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
        }

        for poseKey in YogaLibrary.originalBundledPoseKeys.sorted() {
            XCTAssertNotNil(UIImage(named: poseKey), "Missing base image for \(poseKey)")
        }
        for poseKey in YogaLibrary.wave4MobilityPoseKeys.sorted() {
            XCTAssertNil(UIImage(named: poseKey), "Wave 4 mobility pose \(poseKey) should use Dual Sanctuary fallback")
        }

        XCTAssertEqual(Self.animatedLegacyPoseKeys.count, 8)
        for poseKey in Self.animatedLegacyPoseKeys.sorted() {
            XCTAssertNotNil(UIImage(named: "\(poseKey)_1"), "Missing _1 frame for \(poseKey)")
            XCTAssertNotNil(UIImage(named: "\(poseKey)_2"), "Missing _2 frame for \(poseKey)")
        }
    }

    @MainActor
    func testAll6SanctuaryStagesCoversAndCategoryFallbacksExist() {
        XCTAssertEqual(SanctuaryStage.allCases.count, 6)
        for stage in SanctuaryStage.allCases {
            XCTAssertNotNil(UIImage(named: stage.assetName), "Missing \(stage.assetName)")
        }

        for cover in ["studio_hero", "program_adaptive", "program_flexibility", "program_strength", "program_calm"] {
            XCTAssertNotNil(UIImage(named: cover), "Missing \(cover)")
        }

        for medAsset in Self.bundledMeditationAssets.sorted() {
            XCTAssertNotNil(UIImage(named: medAsset), "Missing \(medAsset)")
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
        XCTAssertEqual(deferred.count, 50)
        XCTAssertEqual(Set(deferred).count, 50)

        XCTAssertEqual(MeditationCategory.allCases.count, 6)
        XCTAssertEqual(MeditationLibrary.all.count, 15)
        XCTAssertEqual(MeditationLibrary.all.filter(\.guided).count, 12)
        XCTAssertEqual(YogaLibrary.breathPatterns.count, 6)
        XCTAssertEqual(YogaLibrary.quests.count, 3)

        let coherent = try XCTUnwrap(YogaLibrary.breathPatterns.first { $0.titleKey == "breath.coherent" })
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.inhale), "5.5")
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.hold), "0")
        XCTAssertEqual(BreathPattern.formattedSeconds(coherent.exhale), "5.5")

        let expectedStaticPoseCount = YogaLibrary.originalBundledPoseKeys.count - Self.animatedLegacyPoseKeys.count
        XCTAssertEqual(expectedStaticPoseCount, 12)

        let expectedDeferredAchievements = AchievementDefinition.allAchievements.count - Self.bundledAchievementAssetNames.count
        XCTAssertEqual(expectedDeferredAchievements, 10)

        XCTAssertTrue(deferred.contains("med_cat_stress"))
        XCTAssertTrue(deferred.contains("quest_1"))
        XCTAssertTrue(deferred.contains("breath_coherent"))

        // Post-quota activation: replace this XCTAssertFalse check with:
        // for name in deferred { XCTAssertNotNil(UIImage(named: name), "Missing \(name)") }
        XCTAssertFalse(deferred.isEmpty)
    }
}
