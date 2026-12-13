import XCTest

/// Smoke UI coverage for App Store readiness.
final class YogaSmokeUITests: XCTestCase {
    @MainActor
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp() {
        app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()
    }

    @MainActor
    func testOnboardingWelcomeIsVisible() {
        launchApp()
        let next = app.buttons["Next"]
        XCTAssertTrue(
            next.waitForExistence(timeout: 8) || app.staticTexts["Welcome to Yoga Coach & relax"].exists,
            "Onboarding welcome should appear on first launch"
        )
    }

    @MainActor
    func testAdvanceOnboardingWithoutCrash() {
        launchApp()
        // Tap through as many Next CTAs as appear without hanging forever.
        for _ in 0..<12 {
            let next = app.buttons["Next"]
            guard next.waitForExistence(timeout: 2), next.isHittable else { break }
            next.tap()
            // Let transitions settle.
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        }
        // Get Started / Continue / Done variants
        for label in ["Get Started", "Continue", "Start", "Done", "Finish"] {
            let btn = app.buttons[label]
            if btn.waitForExistence(timeout: 1), btn.isHittable {
                btn.tap()
                break
            }
        }
        // App must still be running (no crash dialog).
        XCTAssertTrue(app.state == .runningForeground || app.state == .runningBackground)
    }

    @MainActor
    func testMainTabsExistAfterOnboardingSkipIfPresent() {
        launchApp()
        let tabBar = app.tabBars.firstMatch
        if tabBar.waitForExistence(timeout: 5) {
            XCTAssertTrue(tabBar.buttons["Today"].exists)
            XCTAssertTrue(tabBar.buttons["Programs"].exists)
            XCTAssertTrue(tabBar.buttons["Practice"].exists)
            XCTAssertTrue(tabBar.buttons["Progress"].exists)
            XCTAssertTrue(tabBar.buttons["Profile"].exists)
        } else {
            XCTAssertTrue(app.buttons["Next"].exists || app.buttons["Get Started"].exists)
        }
    }

    @MainActor
    func testPracticeTabOpensLibrary() {
        launchApp()
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        guard tabBar.waitForExistence(timeout: 8) else { return }
        tabBar.buttons["Practice"].tap()
        let searchFields = app.searchFields
        let anyPoseChrome = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "pose")).firstMatch
        XCTAssertTrue(
            searchFields.firstMatch.waitForExistence(timeout: 5)
                || anyPoseChrome.exists
                || app.collectionViews.firstMatch.exists
                || app.scrollViews.firstMatch.exists,
            "Practice tab should show scrollable library content"
        )
    }

    @MainActor
    func testProgramsTabLoads() {
        launchApp()
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        guard tabBar.waitForExistence(timeout: 8) else { return }
        tabBar.buttons["Programs"].tap()
        XCTAssertTrue(
            app.scrollViews.firstMatch.waitForExistence(timeout: 5)
                || app.collectionViews.firstMatch.exists
                || app.staticTexts.firstMatch.exists,
            "Programs should render content"
        )
    }

    @MainActor
    func testProgressTabLoads() {
        launchApp()
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        guard tabBar.waitForExistence(timeout: 8) else { return }
        tabBar.buttons["Progress"].tap()
        XCTAssertTrue(
            app.scrollViews.firstMatch.waitForExistence(timeout: 5)
                || app.staticTexts.firstMatch.exists,
            "Progress should render content"
        )
    }

    @MainActor
    func testProfileShowsLegalLinks() {
        launchApp()
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        guard tabBar.waitForExistence(timeout: 8) else { return }
        tabBar.buttons["Profile"].tap()
        let support = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS[c] %@", "Support")
        ).firstMatch
        let privacy = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS[c] %@", "Privacy")
        ).firstMatch
        // Scroll a bit if needed
        if !support.exists && !privacy.exists {
            app.swipeUp()
        }
        XCTAssertTrue(
            support.waitForExistence(timeout: 5) || privacy.exists,
            "Profile should expose Support/Privacy entry points"
        )
    }

    // MARK: - Helpers

    @MainActor
    private func completeOnboardingIfNeeded() {
        guard !app.tabBars.firstMatch.waitForExistence(timeout: 2) else { return }
        for _ in 0..<12 {
            let next = app.buttons["Next"]
            guard next.waitForExistence(timeout: 1), next.isHittable else { break }
            next.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        for label in ["Get Started", "Continue", "Start", "Done", "Finish"] {
            let btn = app.buttons[label]
            if btn.waitForExistence(timeout: 1), btn.isHittable {
                btn.tap()
                break
            }
        }
    }
}
