import XCTest

/// Smoke UI coverage for App Store readiness.
final class YogaSmokeUITests: XCTestCase {
    @MainActor
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp(skipOnboarding: Bool = false, resetOnboarding: Bool = false) {
        app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        if resetOnboarding {
            app.launchArguments += ["-reset-onboarding"]
            app.launchEnvironment["UITEST_RESET_ONBOARDING"] = "1"
        } else if skipOnboarding {
            app.launchArguments += ["-skip-onboarding"]
            app.launchEnvironment["UITEST_SKIP_ONBOARDING"] = "1"
        }
        app.launch()
    }

    @MainActor
    func testOnboardingWelcomeIsVisible() {
        launchApp(resetOnboarding: true)
        let next = app.buttons["Next"]
        XCTAssertTrue(
            next.waitForExistence(timeout: 8) || app.staticTexts["Welcome to Yoga Coach & relax"].exists,
            "Onboarding welcome should appear on first launch"
        )
    }

    @MainActor
    func testAdvanceOnboardingWithoutCrash() {
        launchApp(resetOnboarding: true)
        XCTAssertTrue(
            app.buttons["Next"].waitForExistence(timeout: 8),
            "Onboarding should start with Next button visible"
        )
        // Tap through steps 0..7; step 8 (plan generation) hides the CTA for ~3s before showing "Begin".
        for _ in 0..<12 {
            let next = app.buttons["Next"]
            guard next.waitForExistence(timeout: 2), next.isHittable else { break }
            next.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        }
        let beginButton = app.buttons["Begin"]
        XCTAssertTrue(beginButton.waitForExistence(timeout: 8), "Final onboarding step should present Begin CTA")
        beginButton.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 8), "Completing onboarding should enter main tabs")
        XCTAssertTrue(app.state == .runningForeground || app.state == .runningBackground)
    }

    @MainActor
    func testMainTabsExistAfterOnboardingSkipIfPresent() {
        launchApp(skipOnboarding: true)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Main tabs should appear when onboarding is skipped")
        XCTAssertTrue(tabBar.buttons["Today"].exists)
        XCTAssertTrue(tabBar.buttons["Programs"].exists)
        XCTAssertTrue(tabBar.buttons["Practice"].exists)
        XCTAssertTrue(tabBar.buttons["Progress"].exists)
        XCTAssertTrue(tabBar.buttons["Profile"].exists)
    }

    @MainActor
    func testPracticeTabOpensLibrary() {
        launchApp(skipOnboarding: true)
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Main tabs should appear")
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
        launchApp(skipOnboarding: true)
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Main tabs should appear")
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
        launchApp(skipOnboarding: true)
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Main tabs should appear")
        tabBar.buttons["Progress"].tap()
        XCTAssertTrue(
            app.scrollViews.firstMatch.waitForExistence(timeout: 5)
                || app.staticTexts.firstMatch.exists,
            "Progress should render content"
        )
    }

    @MainActor
    func testProfileShowsLegalLinks() {
        launchApp(skipOnboarding: true)
        completeOnboardingIfNeeded()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 8), "Main tabs should appear")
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
        // Step 8 ("Building your plan...") runs ~3s before presenting "Begin".
        let begin = app.buttons["Begin"]
        if begin.waitForExistence(timeout: 8), begin.isHittable {
            begin.tap()
            return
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
