import SwiftUI
import UIKit
import XCTest
@testable import Yoga1

final class Wave6MotionAndPolishTests: XCTestCase {

    func testNormalizedTiltRejectsNegativeMaxRadians() {
        let negativeMax = MotionParallaxManager.normalizedTilt(roll: 0.3, pitch: 0.9, maxRadians: -0.45)
        XCTAssertEqual(negativeMax.x, 0, accuracy: 1e-9)
        XCTAssertEqual(negativeMax.y, 0, accuracy: 1e-9)

        let negativeInputsAndMax = MotionParallaxManager.normalizedTilt(roll: -0.3, pitch: -0.2, maxRadians: -0.45)
        XCTAssertEqual(negativeInputsAndMax.x, 0, accuracy: 1e-9)
        XCTAssertEqual(negativeInputsAndMax.y, 0, accuracy: 1e-9)
    }

    func testMotionParallaxManagerNonIsolatedDeinitFromDetachedTask() async {
        // Regression test: releasing a @MainActor MotionParallaxManager off the main executor
        // must not trap in swift_task_deinitOnExecutorImpl on Simulator.
        for _ in 0..<5 {
            await Task.detached(priority: .userInitiated) {
                let instance = await MainActor.run {
                    let manager = MotionParallaxManager()
                    manager.beginObserving()
                    manager.endObserving()
                    return manager
                }
                _ = instance
            }.value
        }
    }

    @MainActor
    func testSanctuaryDayGlassTintLuminosityAndNightContrast() throws {
        var dayR: CGFloat = 0
        var dayG: CGFloat = 0
        var dayB: CGFloat = 0
        var dayA: CGFloat = 0
        let dayColor = UIColor(SanctuaryPalette.day.glassTint)
        XCTAssertTrue(dayColor.getRed(&dayR, green: &dayG, blue: &dayB, alpha: &dayA))

        let dayLuminance = 0.2126 * dayR + 0.7152 * dayG + 0.0722 * dayB
        XCTAssertGreaterThan(dayLuminance, 0.95)
        XCTAssertEqual(dayA, 0.46, accuracy: 0.02)

        var nightR: CGFloat = 0
        var nightG: CGFloat = 0
        var nightB: CGFloat = 0
        var nightA: CGFloat = 0
        let nightColor = UIColor(SanctuaryPalette.night.glassTint)
        XCTAssertTrue(nightColor.getRed(&nightR, green: &nightG, blue: &nightB, alpha: &nightA))

        let nightLuminance = 0.2126 * nightR + 0.7152 * nightG + 0.0722 * nightB
        XCTAssertGreaterThan(dayLuminance, nightLuminance)
        XCTAssertEqual(nightA, 0.12, accuracy: 0.02)
    }

    @MainActor
    func testSanctuaryArtworkShapeAndPortalRenderSanity() {
        XCTAssertEqual(SanctuaryArtworkShape.circle, SanctuaryArtworkShape.circle)
        XCTAssertEqual(SanctuaryArtworkShape.rounded(20), SanctuaryArtworkShape.rounded(20))
        XCTAssertNotEqual(SanctuaryArtworkShape.circle, SanctuaryArtworkShape.rounded(20))
        XCTAssertNotEqual(SanctuaryArtworkShape.rounded(12), SanctuaryArtworkShape.rounded(20))

        let portals = VStack {
            SanctuaryArtworkPortal(
                assetName: "sanctuary_stage_1",
                size: 88,
                shape: .circle,
                paletteOverride: .day
            )
            SanctuaryArtworkPortal(
                assetName: "warrior_i_1",
                size: 120,
                shape: .rounded(24),
                opacity: 0.75,
                borderWidth: 0,
                paletteOverride: .night
            )
        }
        .environment(ThemeManager.shared)
        .card3DTilt(maxTilt: 8, cornerRadius: 24, specularGlare: true, enableGyro: false)

        let host = UIHostingController(rootView: portals)
        host.view.frame = CGRect(x: 0, y: 0, width: 320, height: 320)
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        XCTAssertGreaterThan(host.view.bounds.width, 0)
        XCTAssertGreaterThan(host.view.bounds.height, 0)
    }

    @MainActor
    func testBundledWave2BatchBCAndPoseFrameAssetsExist() throws {
        let batchBSpotCheck = [
            "breath_box",
            "breath_deep",
            "breath_fire",
            "med_cat_anxiety",
            "med_cat_gratitude",
            "med_cat_stress",
            "onb_welcome",
            "onb_goal",
            "onb_sanctuary",
            "onb_ready",
            "quest_1",
            "quest_2",
            "quest_3"
        ]

        let batchCMedals = [
            "achievement_ai_precision_90",
            "achievement_mastery_10",
            "achievement_mastery_all",
            "achievement_minutes_60",
            "achievement_minutes_300",
            "achievement_minutes_1000",
            "achievement_night_owl",
            "achievement_sanctuary_grove",
            "achievement_sanctuary_eternal",
            "achievement_streak_14"
        ]

        let wave2PoseFrames = [
            "warrior_i_1",
            "warrior_i_2",
            "warrior_ii_1"
        ]

        let batchAAssets = [
            "sanctuary_stage_1",
            "sanctuary_stage_2",
            "sanctuary_stage_3",
            "sanctuary_stage_4",
            "sanctuary_stage_5",
            "sanctuary_stage_6",
            "studio_hero",
            "program_adaptive",
            "program_flexibility",
            "program_strength",
            "program_calm",
            "med_cat_morning",
            "med_cat_focus",
            "med_cat_sleep",
            "category_balance",
            "category_flexibility",
            "category_strength"
        ]

        let all43Assets = batchAAssets + batchBSpotCheck + batchCMedals + wave2PoseFrames
        XCTAssertEqual(all43Assets.count, 43)
        XCTAssertEqual(Set(all43Assets).count, 43)

        for assetName in batchBSpotCheck + batchCMedals + wave2PoseFrames {
            let image = try XCTUnwrap(UIImage(named: assetName), "Missing Wave 2 asset \(assetName)")
            XCTAssertGreaterThan(image.size.width, 0, "Zero-width image for \(assetName)")
            XCTAssertGreaterThan(image.size.height, 0, "Zero-height image for \(assetName)")
        }
    }

    func testCard3DTiltMathIncreasesWithMaxTiltAndRejectsInvalidMaxDrag() {
        let smallMax = Card3DTiltModifier.tiltDegrees(drag: 30, maxDrag: 60, maxTilt: 6)
        let largeMax = Card3DTiltModifier.tiltDegrees(drag: 30, maxDrag: 60, maxTilt: 12)
        XCTAssertEqual(smallMax, 3.0, accuracy: 1e-6)
        XCTAssertEqual(largeMax, 6.0, accuracy: 1e-6)
        XCTAssertGreaterThan(largeMax, smallMax)
        XCTAssertEqual(Card3DTiltModifier.tiltDegrees(drag: 30, maxDrag: 0, maxTilt: 12), 0.0)
        XCTAssertEqual(Card3DTiltModifier.tiltDegrees(drag: .nan, maxDrag: 60, maxTilt: 12), 0.0)
    }

    func testMinutesNextMilestoneProgressesPast100Minutes() {
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 0), 60)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 59), 60)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 60), 150)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 149), 150)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 150), 300)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 999), 1000)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 1000), 2000)
        XCTAssertEqual(MinutesStatsDetailView.nextMilestone(for: 5200), 6000)
    }

    @MainActor
    func testSharePostcardRendersOpaqueCardAndStory9x16Bitmaps() throws {
        let cardView = AchievementCard(
            achievementKey: "achievement.first_step",
            achievementTitle: "First Step",
            userName: "Maya",
            level: 3,
            streak: 7,
            minutes: 120
        )
        let cardImage = try XCTUnwrap(AchievementShareSheet.renderUIImage(for: cardView, scale: 2))
        XCTAssertEqual(cardImage.size.width / cardImage.size.height, 340.0 / 420.0, accuracy: 0.02)

        let storyView = SanctuaryPostcardView(
            achievementKey: "achievement.first_step",
            achievementTitle: "First Step",
            userName: "Maya",
            level: 3,
            streak: 7,
            minutes: 120,
            stage: .stoneCourtyard
        )
        let storyImage = try XCTUnwrap(AchievementShareSheet.renderUIImage(for: storyView, scale: 2))
        XCTAssertEqual(storyImage.size.width / storyImage.size.height, 9.0 / 16.0, accuracy: 0.01)
    }
}
