import XCTest

/// Navigates every main tab after forcing a completed-onboarding seed via launch env.
final class YogaTabCoverageUITests: XCTestCase {
    @MainActor
    func testAllMainTabsRenderWithoutCrash() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing", "-skip-onboarding"]
        app.launchEnvironment["UITEST_SKIP_ONBOARDING"] = "1"
        app.launch()

        // Complete onboarding if skip flag is not yet wired in app.
        if !app.tabBars.firstMatch.waitForExistence(timeout: 3) {
            for _ in 0..<14 {
                let next = app.buttons["Next"]
                if next.waitForExistence(timeout: 1), next.isHittable { next.tap() }
                else { break }
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
            for label in ["Begin", "Get Started", "Continue", "Start", "Done"] {
                let btn = app.buttons[label]
                if btn.waitForExistence(timeout: 1), btn.isHittable {
                    btn.tap()
                    break
                }
            }
        }

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 12), "Main tabs should appear")

        for tab in ["Today", "Programs", "Practice", "Progress", "Profile"] {
            XCTAssertTrue(tabBar.buttons[tab].exists, "Missing tab \(tab)")
            tabBar.buttons[tab].tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            XCTAssertEqual(app.state, .runningForeground, "App crashed on tab \(tab)")
            // Capture for manual review in xcresult / attachments.
            let shot = app.screenshot()
            let attachment = XCTAttachment(screenshot: shot)
            attachment.name = "tab-\(tab)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        // Profile legal links
        tabBar.buttons["Profile"].tap()
        app.swipeUp()
        let legal = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS[c] %@ OR label CONTAINS[c] %@", "Privacy", "Support")
        ).firstMatch
        XCTAssertTrue(legal.waitForExistence(timeout: 5), "Profile should show Privacy/Support")
    }
}
