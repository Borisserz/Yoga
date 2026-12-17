import SwiftUI
import UIKit
import XCTest
@testable import Yoga1

final class Wave7WowFeaturesTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "com.borisdev.Yoga.wave7tests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
    }

    // MARK: - Body Heatmap Analytics

    @MainActor
    func testBodyHeatmapAggregates7DayMultiPoseAndIgnoresStaleSessions() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let refDate = Date(timeIntervalSince1970: 1_765_843_200) // fixed reference day
        let twoDaysAgo = try XCTUnwrap(calendar.date(byAdding: .day, value: -2, to: refDate))
        let tenDaysAgo = try XCTUnwrap(calendar.date(byAdding: .day, value: -10, to: refDate))

        let sessions = [
            SessionRecord(date: refDate, durationMinutes: 12, poseKey: "cat_cow", poseKeys: ["cat_cow", "cobra"]),
            SessionRecord(date: twoDaysAgo, durationMinutes: 10, poseKey: "warrior_i", poseKeys: ["warrior_i"]),
            SessionRecord(date: twoDaysAgo, durationMinutes: 8, poseKey: "meditation_focus", poseKeys: nil),
            // Outside 7-day window — must be ignored
            SessionRecord(date: tenDaysAgo, durationMinutes: 60, poseKey: "plank", poseKeys: ["plank", "boat"])
        ]

        let summary = BodyHeatmapAnalytics.compute(sessions: sessions, referenceDate: refDate, calendar: calendar)
        XCTAssertGreaterThan(summary.totalActiveZones, 0)
        XCTAssertEqual(summary.load(for: .back).sessionHits, 1)
        XCTAssertEqual(summary.load(for: .shoulders).sessionHits, 2)
        XCTAssertEqual(summary.load(for: .core).sessionHits, 1)
        XCTAssertEqual(summary.load(for: .calm).sessionHits, 1)
        XCTAssertEqual(summary.load(for: .calm).minutes, 8)
        XCTAssertEqual(summary.load(for: .hamstrings).sessionHits, 0)
        XCTAssertTrue(summary.neglectedZones.contains(.hamstrings))

        for zone in BodyFocusZone.allCases {
            let intensity = summary.load(for: zone).normalizedIntensity
            XCTAssertGreaterThanOrEqual(intensity, 0.0)
            XCTAssertLessThanOrEqual(intensity, 1.0)
        }
    }

    // MARK: - Sanctuary Tape Ruler Math & Rendering

    func testSanctuaryTapeRulerSnappingClampsAndAlignsSteps() {
        XCTAssertEqual(SanctuaryTapeRuler.snappedValue(raw: 1, in: 5...45, step: 1), 5)
        XCTAssertEqual(SanctuaryTapeRuler.snappedValue(raw: 99, in: 5...45, step: 1), 45)
        XCTAssertEqual(SanctuaryTapeRuler.snappedValue(raw: 17, in: 5...45, step: 1), 17)
        XCTAssertEqual(SanctuaryTapeRuler.snappedValue(raw: 13, in: 5...45, step: 5), 15)
        XCTAssertEqual(SanctuaryTapeRuler.snappedValue(raw: 12, in: 5...45, step: 5), 10)
    }

    @MainActor
    func testBodyMapAndTapeRulerRenderInHostingController() {
        let sampleSummary = BodyHeatmapAnalytics.compute(sessions: [
            SessionRecord(durationMinutes: 15, poseKey: "downward_dog", poseKeys: ["downward_dog", "tadasana"])
        ])

        let content = VStack {
            YogaBodyMapView(
                mode: .selector(selected: [.back, .shoulders], onToggle: { _ in }),
                palette: .day,
                height: 200
            )
            YogaBodyMapView(
                mode: .heatmap(summary: sampleSummary, selectedZone: .back, onSelect: { _ in }),
                palette: .night,
                height: 200
            )
            SanctuaryTapeRuler(
                title: "Session Duration",
                unit: "min",
                range: 5...45,
                step: 5,
                value: .constant(15),
                palette: .day
            )
        }

        let host = UIHostingController(rootView: content)
        host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 600)
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        XCTAssertGreaterThan(host.view.bounds.width, 0)
        XCTAssertGreaterThan(host.view.bounds.height, 0)
    }

    func testBalanceLotusGeometryCoversAllZones() {
        let rect = CGRect(x: 0, y: 0, width: 320, height: 296)
        let maxRadius: CGFloat = 92
        XCTAssertEqual(Set(BalanceLotusGeometry.orderedZones), Set(BodyFocusZone.allCases))
        XCTAssertFalse(BalanceLotusGeometry.guideRingsPath(in: rect, maxRadius: maxRadius).isEmpty)

        for zone in BodyFocusZone.allCases {
            let restingBloom = BalanceLotusGeometry.bloomFactor(intensity: 0.0, isSelected: false, isActive: false)
            let activeBloom = BalanceLotusGeometry.bloomFactor(intensity: 0.85, isSelected: true, isActive: true)
            let restingPetal = BalanceLotusGeometry.petalPath(for: zone, bloomFactor: restingBloom, in: rect, maxRadius: maxRadius)
            let activePetal = BalanceLotusGeometry.petalPath(for: zone, bloomFactor: activeBloom, in: rect, maxRadius: maxRadius)
            let vein = BalanceLotusGeometry.petalVeinPath(for: zone, bloomFactor: activeBloom, in: rect, maxRadius: maxRadius)

            XCTAssertFalse(restingPetal.isEmpty, "Empty resting petal for \(zone)")
            XCTAssertFalse(activePetal.isEmpty, "Empty active petal for \(zone)")
            XCTAssertFalse(vein.isEmpty, "Empty petal vein for \(zone)")
            let restingArea = restingPetal.boundingRect.width * restingPetal.boundingRect.height
            let activeArea = activePetal.boundingRect.width * activePetal.boundingRect.height
            XCTAssertGreaterThan(activeArea, restingArea, "Active bloom should exceed resting bloom for \(zone)")
        }
    }

    // MARK: - Spotlight Tour State Machine

    @MainActor
    func testSpotlightTourProgressionAndResetWithIsolatedDefaults() {
        let manager = YogaSpotlightTourManager(defaults: defaults)
        XCTAssertFalse(manager.hasCompletedTour)
        XCTAssertFalse(manager.isTourActive)
        XCTAssertEqual(YogaSpotlightStep.allCases.count, 7)

        manager.restartTour()
        XCTAssertTrue(manager.isTourActive)
        XCTAssertEqual(manager.currentStep, .dailyPlan)
        XCTAssertEqual(manager.currentStep.tabIndex, 0)

        let expectedSteps: [YogaSpotlightStep] = [
            .sanctuary, .mindfulHub, .flowBuilder, .programsTab, .practiceStudio, .progressHeatmap
        ]
        for expected in expectedSteps {
            manager.nextStep()
            XCTAssertEqual(manager.currentStep, expected)
        }

        XCTAssertEqual(YogaSpotlightStep.programsTab.tabIndex, 1)
        XCTAssertEqual(YogaSpotlightStep.programsTab.highlightsTabBarSlot, 1)
        XCTAssertEqual(YogaSpotlightStep.practiceStudio.tabIndex, 2)
        XCTAssertEqual(YogaSpotlightStep.practiceStudio.highlightsTabBarSlot, 2)
        XCTAssertEqual(YogaSpotlightStep.progressHeatmap.tabIndex, 3)
        XCTAssertEqual(YogaSpotlightStep.progressHeatmap.highlightsTabBarSlot, 3)

        manager.previousStep()
        XCTAssertEqual(manager.currentStep, .practiceStudio)
        manager.nextStep()
        XCTAssertEqual(manager.currentStep, .progressHeatmap)

        manager.nextStep()
        XCTAssertFalse(manager.isTourActive)
        XCTAssertTrue(manager.hasCompletedTour)

        manager.reset()
        XCTAssertFalse(manager.hasCompletedTour)
        XCTAssertFalse(manager.isTourActive)
        XCTAssertEqual(manager.currentStep, .dailyPlan)
    }

    // MARK: - Wave C Localization

    func testWaveCStringsExistInBothEnglishAndRussianBundles() throws {
        let enPath = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let ruPath = try XCTUnwrap(Bundle.main.path(forResource: "ru", ofType: "lproj"))
        let enBundle = try XCTUnwrap(Bundle(path: enPath))
        let ruBundle = try XCTUnwrap(Bundle(path: ruPath))

        let keys = [
            "Body Heatmap",
            "7-day anatomical balance across your flows",
            "Practice this zone",
            "Today's Adaptive Plan",
            "Replay App Tour",
            "Start Practicing",
            "tour.mindful_hub.title",
            "tour.flow_builder.title",
            "tour.programs.title",
            "tour.practice_studio.desc",
            "tour.progress_heatmap.title"
        ]

        for key in keys {
            let en = NSLocalizedString(key, tableName: nil, bundle: enBundle, value: "__MISSING__", comment: "")
            let ru = NSLocalizedString(key, tableName: nil, bundle: ruBundle, value: "__MISSING__", comment: "")
            XCTAssertNotEqual(en, "__MISSING__", "Missing EN for \(key)")
            XCTAssertNotEqual(ru, "__MISSING__", "Missing RU for \(key)")
        }
    }
}
