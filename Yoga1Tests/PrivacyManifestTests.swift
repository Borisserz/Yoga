import XCTest
@testable import Yoga1

final class PrivacyManifestTests: XCTestCase {

    private func loadPlist(at url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        return try XCTUnwrap(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            "Privacy manifest at \(url.path) must parse as a valid Property List dictionary"
        )
    }

    func testMainAppPrivacyManifestIsValidAndDeclaresRequiredTypes() throws {
        let embeddedURL = Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy")
        let sourceFallbackURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Yoga1")
            .appendingPathComponent("PrivacyInfo.xcprivacy")

        let url = try XCTUnwrap(
            embeddedURL ?? (FileManager.default.fileExists(atPath: sourceFallbackURL.path) ? sourceFallbackURL : nil),
            "Main app PrivacyInfo.xcprivacy must exist"
        )
        let plist = try loadPlist(at: url)

        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual(plist["NSPrivacyTrackingDomains"] as? [String], [])

        let apiTypes = try XCTUnwrap(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let userDefaultsEntry = try XCTUnwrap(
            apiTypes.first { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryUserDefaults" }
        )
        let reasons = Set(userDefaultsEntry["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? [])
        XCTAssertTrue(reasons.contains("CA92.1"))
        XCTAssertTrue(reasons.contains("1C8F.1"))

        let collected = try XCTUnwrap(plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        let types = Set(collected.compactMap { $0["NSPrivacyCollectedDataType"] as? String })
        let requiredTypes = [
            "NSPrivacyCollectedDataTypeFitness",
            "NSPrivacyCollectedDataTypeName",
            "NSPrivacyCollectedDataTypeUserID",
            "NSPrivacyCollectedDataTypeOtherUserContent",
            "NSPrivacyCollectedDataTypeProductInteraction",
            "NSPrivacyCollectedDataTypeCrashData",
            "NSPrivacyCollectedDataTypePerformanceData",
            "NSPrivacyCollectedDataTypeDeviceID"
        ]
        for required in requiredTypes {
            XCTAssertTrue(types.contains(required), "Missing collected data type: \(required)")
        }
        for entry in collected {
            XCTAssertEqual(entry["NSPrivacyCollectedDataTypeTracking"] as? Bool, false)
        }
    }

    func testWidgetExtensionPrivacyManifestIsValidAndDeclaresUserDefaultsReasons() throws {
        let embeddedWidgetURL = Bundle.main.builtInPlugInsURL?
            .appendingPathComponent("Yoga1Widgets.appex")
            .appendingPathComponent("PrivacyInfo.xcprivacy")
        let sourceFallbackURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Yoga1Widgets")
            .appendingPathComponent("PrivacyInfo.xcprivacy")

        let url = try XCTUnwrap(
            (embeddedWidgetURL.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil })
                ?? (FileManager.default.fileExists(atPath: sourceFallbackURL.path) ? sourceFallbackURL : nil),
            "Yoga1Widgets/PrivacyInfo.xcprivacy must exist"
        )
        let plist = try loadPlist(at: url)

        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual(plist["NSPrivacyTrackingDomains"] as? [String], [])

        let apiTypes = try XCTUnwrap(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let userDefaultsEntry = try XCTUnwrap(
            apiTypes.first { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryUserDefaults" }
        )
        let reasons = Set(userDefaultsEntry["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? [])
        XCTAssertTrue(reasons.contains("CA92.1"))
        XCTAssertTrue(reasons.contains("1C8F.1"))
    }
}
