import XCTest

/// Opt-in UI test used exclusively by `scripts/capture_appstore_raw.py`
/// to capture localized Day and Night simulator screenshots for App Store Connect.
final class YogaAppStoreCaptureUITests: XCTestCase {
    @MainActor
    func testCaptureScreens() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(
            env["CAPTURE_APPSTORE_SCREENSHOTS"] == "1",
            "Opt-in App Store capture only"
        )

        let outDir = env["CAPTURE_OUT_DIR"] ?? NSTemporaryDirectory()
        let lang = env["CAPTURE_LANG"] ?? "en"
        let mode = env["CAPTURE_MODE"] ?? "day"
        let only = env["CAPTURE_ONLY"] ?? ""

        try FileManager.default.createDirectory(
            atPath: outDir,
            withIntermediateDirectories: true
        )

        let app = XCUIApplication()
        app.launchArguments += [
            "-ui-testing",
            "-skip-onboarding",
            "-yoga_completed_spotlight_tour_v1", "YES",
            "-hasCompletedOnboarding", "YES",
            "-yoga_selected_language_v1", lang,
            "-yoga.theme.appearanceMode", mode,
            "-AppleLanguages", "(\(lang))",
            "-AppleLocale", lang == "ru" ? "ru_RU" : "en_US"
        ]
        app.launchEnvironment["UITEST_SKIP_ONBOARDING"] = "1"
        app.launch()

        // Ensure main tabs appear (supports both iPhone bottom tab bar and iPad top tab bar).
        let todayButton = tabButton(in: app, titles: ["Today", "Сегодня"])
        XCTAssertTrue(todayButton.waitForExistence(timeout: 18), "Main tabs did not appear")
        settle(1.3)

        if only == "trophy" {
            let sanctuaryCard = findElement(
                in: app,
                containingAny: ["Eternal Sanctuary", "Вечное святилище", "Stage 6", "Стадия 6"]
            )
            if !sanctuaryCard.exists || !sanctuaryCard.isHittable {
                app.swipeUp()
                settle(0.6)
            }
            if sanctuaryCard.waitForExistence(timeout: 5) {
                sanctuaryCard.tap()
                settle(1.2)
                let vaultCard = findElement(
                    in: app,
                    containingAny: ["Trophy Vault", "Зал трофеев"]
                )
                if !vaultCard.exists || !vaultCard.isHittable {
                    app.swipeUp()
                    settle(0.6)
                }
                if vaultCard.waitForExistence(timeout: 5) {
                    vaultCard.tap()
                    settle(1.2)
                    saveScreenshot("10_trophy_vault.png", to: outDir)
                }
            }
            return
        }

        if mode == "day" {
            try captureDayPass(app: app, outDir: outDir)
        } else {
            try captureNightPass(app: app, outDir: outDir)
        }
    }

    @MainActor
    private func captureDayPass(app: XCUIApplication, outDir: String) throws {
        // 1. Today screen (at top)
        saveScreenshot("01_today.png", to: outDir)

        // 2. Sanctuary screen (tap floating Sanctuary preview card on Today)
        let sanctuaryCard = findElement(
            in: app,
            containingAny: ["Eternal Sanctuary", "Вечное святилище", "Stage 6", "Стадия 6"]
        )
        if !sanctuaryCard.exists || !sanctuaryCard.isHittable {
            app.swipeUp()
            settle(0.6)
        }
        if sanctuaryCard.waitForExistence(timeout: 5) {
            sanctuaryCard.tap()
            settle(1.3)
            saveScreenshot("02_sanctuary_day.png", to: outDir)
            tapBack(in: app)
            settle(0.8)
        }

        // 3. Practice Builder (tap Build Practice Bento card on Today)
        let builderBtn = app.buttons["today.buildPracticeButton"]
        if !builderBtn.exists || !builderBtn.isHittable {
            app.swipeUp()
            settle(0.6)
        }
        if builderBtn.waitForExistence(timeout: 5) {
            builderBtn.tap()
            settle(1.0)
            // Select two focus zones so the Balance Lotus illuminates nicely
            for terms in [["Shoulders", "Плечи"], ["Hips", "Бёдра"], ["Calm", "Покой"]] {
                let chip = findElement(in: app, containingAny: terms)
                if chip.exists && chip.isHittable {
                    chip.tap()
                    settle(0.25)
                }
            }
            settle(0.4)
            saveScreenshot("04_flow_builder.png", to: outDir)
            dismissSheet(in: app)
            settle(0.7)
        }

        // 4. Programs Tab
        let programsBtn = tabButton(in: app, titles: ["Programs", "Курсы"])
        if programsBtn.waitForExistence(timeout: 5) {
            programsBtn.tap()
            settle(1.2)
            saveScreenshot("07_programs.png", to: outDir)
        }

        // 5. Practice Studio Tab
        let practiceBtn = tabButton(in: app, titles: ["Practice", "Практика"])
        if practiceBtn.waitForExistence(timeout: 5) {
            practiceBtn.tap()
            settle(1.2)
            saveScreenshot("08_studio.png", to: outDir)
        }

        // 6. Progress & Body Anatomy Tab
        let progressBtn = tabButton(in: app, titles: ["Progress", "Прогресс"])
        if progressBtn.waitForExistence(timeout: 5) {
            progressBtn.tap()
            settle(1.2)
            saveScreenshot("09_progress_top.png", to: outDir)
            let bodySegment = findElement(in: app, containingAny: ["Balance Lotus", "Лотос баланса"])
            if bodySegment.waitForExistence(timeout: 4), bodySegment.isHittable {
                bodySegment.tap()
                settle(1.0)
            }
            saveScreenshot("09_progress.png", to: outDir)
        }
    }

    @MainActor
    private func captureNightPass(app: XCUIApplication, outDir: String) throws {
        // 1. Living Sanctuary (Night Obsidian/Jade — glowing lotus & floating temple island)
        let sanctuaryCard = findElement(
            in: app,
            containingAny: ["Eternal Sanctuary", "Вечное святилище", "Stage 6", "Стадия 6"]
        )
        if !sanctuaryCard.exists || !sanctuaryCard.isHittable {
            app.swipeUp()
            settle(0.6)
        }
        if sanctuaryCard.waitForExistence(timeout: 5) {
            sanctuaryCard.tap()
            settle(1.4)
            saveScreenshot("02_sanctuary_night.png", to: outDir)

            // 2. Trophy Vault (from Sanctuary)
            let vaultCard = findElement(
                in: app,
                containingAny: ["Trophy Vault", "Зал трофеев"]
            )
            if !vaultCard.exists || !vaultCard.isHittable {
                app.swipeUp()
                settle(0.6)
            }
            if vaultCard.waitForExistence(timeout: 5) {
                vaultCard.tap()
                settle(1.2)
                saveScreenshot("10_trophy_vault.png", to: outDir)
                tapBack(in: app)
                settle(0.7)
            }
            tapBack(in: app)
            settle(0.8)
        }

        // 3. Breathing Coach (from Today quick action card)
        let breathCard = findElement(
            in: app,
            containingAny: ["Breathing", "Дыхание"]
        )
        if !breathCard.exists || !breathCard.isHittable {
            app.swipeUp()
            settle(0.6)
        }
        if breathCard.waitForExistence(timeout: 5) {
            breathCard.tap()
            settle(1.0)
            let startBreath = findElement(in: app, containingAny: ["Start Breathing", "Начать дыхание", "Start", "Начать"])
            if startBreath.waitForExistence(timeout: 3), startBreath.isHittable {
                startBreath.tap()
                settle(1.6)
            }
            saveScreenshot("05_breathing.png", to: outDir)
            tapBack(in: app)
            settle(0.8)
        }

        // 4. Meditation Library (from Today quick action card)
        let meditateCard = findElement(
            in: app,
            containingAny: ["Meditate", "Медитация"]
        )
        if meditateCard.waitForExistence(timeout: 5) {
            meditateCard.tap()
            settle(1.2)
            saveScreenshot("06_meditation.png", to: outDir)
            tapBack(in: app)
            settle(0.7)
        }

        // 5. AI Pose Guide (from Practice Studio tab -> Poses segment)
        let practiceBtn = tabButton(in: app, titles: ["Practice", "Практика"])
        if practiceBtn.waitForExistence(timeout: 5) {
            practiceBtn.tap()
            settle(1.0)
            let posesSegment = findElement(in: app, containingAny: ["Poses", "Позы"])
            if posesSegment.waitForExistence(timeout: 4), posesSegment.isHittable {
                posesSegment.tap()
                settle(0.8)
            }
            let poseRow = findElement(
                in: app,
                containingAny: ["Cobra", "Поза Кобры", "Bridge", "Поза Моста", "Downward Dog", "Собака мордой вниз"]
            )
            if !poseRow.exists || !poseRow.isHittable {
                app.swipeUp()
                settle(0.5)
            }
            if poseRow.waitForExistence(timeout: 5) {
                poseRow.tap()
                settle(1.2)
                saveScreenshot("03_pose_guide.png", to: outDir)
            }
        }
    }

    // MARK: - Helpers

    @MainActor
    private func saveScreenshot(_ filename: String, to outDir: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        let url = URL(fileURLWithPath: outDir).appendingPathComponent(filename)
        try? data.write(to: url)
    }

    @MainActor
    private func settle(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    private func tabButton(in app: XCUIApplication, titles: [String]) -> XCUIElement {
        let tabPred = NSPredicate(format: "label IN %@", titles)
        let inTabBar = app.tabBars.buttons.matching(tabPred).firstMatch
        if inTabBar.exists { return inTabBar }
        let anyButton = app.buttons.matching(tabPred).firstMatch
        if anyButton.exists { return anyButton }
        return inTabBar
    }

    @MainActor
    private func findElement(in app: XCUIApplication, containingAny terms: [String]) -> XCUIElement {
        let subpredicates = terms.map { NSPredicate(format: "label CONTAINS[c] %@", $0) }
        let compound = NSCompoundPredicate(orPredicateWithSubpredicates: subpredicates)
        let btnMatch = app.buttons.matching(compound).firstMatch
        if btnMatch.exists { return btnMatch }
        return app.descendants(matching: .any).matching(compound).firstMatch
    }

    @MainActor
    private func tapBack(in app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.waitForExistence(timeout: 3), navBack.isHittable {
            navBack.tap()
        }
    }

    @MainActor
    private func dismissSheet(in app: XCUIApplication) {
        let closeBtn = findElement(in: app, containingAny: ["Close", "Закрыть", "Done", "Готово", "Cancel", "Отмена"])
        if closeBtn.waitForExistence(timeout: 2), closeBtn.isHittable {
            closeBtn.tap()
            return
        }
        app.swipeDown(velocity: .fast)
    }

    @MainActor
    private func scrollGentle(in app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.44))
        start.press(forDuration: 0.05, thenDragTo: end)
    }
}
