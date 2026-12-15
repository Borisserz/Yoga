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
}
