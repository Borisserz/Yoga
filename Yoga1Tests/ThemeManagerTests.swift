import XCTest
import SwiftUI
@testable import Yoga1

final class ThemeManagerTests: XCTestCase {

    @MainActor
    func testAppearanceModePersistsAndMapsColorScheme() throws {
        let suiteName = "com.borisdev.Yoga.theme.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let manager = ThemeManager(defaults: defaults)
        XCTAssertEqual(manager.appearanceMode, .auto)
        XCTAssertNil(manager.preferredColorScheme)

        manager.appearanceMode = .day
        XCTAssertEqual(manager.preferredColorScheme, .light)

        let reloaded = ThemeManager(defaults: defaults)
        XCTAssertEqual(reloaded.appearanceMode, .day)
        XCTAssertFalse(reloaded.palette(for: .dark).isDark)

        reloaded.appearanceMode = .night
        XCTAssertEqual(reloaded.preferredColorScheme, .dark)
        XCTAssertTrue(reloaded.palette(for: .light).isDark)
    }

    @MainActor
    func testAutoModeRespectsSystemColorScheme() throws {
        let suiteName = "com.borisdev.Yoga.theme.auto.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let manager = ThemeManager(defaults: defaults)
        XCTAssertFalse(manager.palette(for: .light).isDark)
        XCTAssertTrue(manager.palette(for: .dark).isDark)
    }
}
