import Foundation
import UIKit
internal import SwiftUI

@MainActor
@Observable
final class VersionManager {
    static let shared = VersionManager()
    nonisolated static let fallbackAppStoreURLString = "https://apps.apple.com/app/yoga-coach-relax/id6795662863"

    enum UpdateRequirement: Equatable {
        case hardUpdate
        case softUpdate
        case noUpdate
    }

    var updateRequirement: UpdateRequirement = .noUpdate
    var hasDismissedSoftUpdate = false
    var appStoreURL: URL?
    private var inFlightCheckTask: Task<Void, Never>?

    private init() {}

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    func checkForUpdates() async {
        if let inFlightCheckTask {
            await inFlightCheckTask.value
            return
        }

        let task = Task { @MainActor in
            await RemoteConfigManager.shared.fetchCloudValues()

            let store = await RemoteConfigManager.shared.appStoreURLString
            appStoreURL = Self.validatedAppStoreURL(from: store)

            #if DEBUG || targetEnvironment(simulator)
            // Don't block local development / TestFlight debug builds.
            updateRequirement = .noUpdate
            return
            #else
            let minVersion = await RemoteConfigManager.shared.minimumAppVersion
            let recVersion = await RemoteConfigManager.shared.recommendedAppVersion
            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
            let next = evaluate(current: current, minimum: minVersion, recommended: recVersion)
            if next != updateRequirement {
                updateRequirement = next
            }
            #endif
        }
        inFlightCheckTask = task
        await task.value
        inFlightCheckTask = nil
    }

    nonisolated static func validatedAppStoreURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let url = URL(string: trimmed) {
            let scheme = url.scheme?.lowercased()
            let host = url.host?.lowercased()
            if (scheme == "https" && host == "apps.apple.com") || scheme == "itms-apps" {
                return url
            }
        }
        return URL(string: fallbackAppStoreURLString)
    }

    func openAppStore() {
        guard let url = appStoreURL else { return }
        UIApplication.shared.open(url)
    }

    func evaluate(current: String, minimum: String, recommended: String) -> UpdateRequirement {
        let trimmedMin = minimum.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedRec = recommended.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedMin.isEmpty && isVersion(current, lessThan: trimmedMin) {
            return .hardUpdate
        }
        if !trimmedRec.isEmpty && isVersion(current, lessThan: trimmedRec) {
            return .softUpdate
        }
        return .noUpdate
    }

    private func isVersion(_ v1: String, lessThan v2: String) -> Bool {
        Self.isVersion(v1, lessThan: v2)
    }

    nonisolated static func isVersion(_ v1: String, lessThan v2: String) -> Bool {
        guard let a = parsedComponents(from: v1),
              let b = parsedComponents(from: v2) else {
            return false
        }
        let n = max(a.count, b.count)
        for i in 0..<n {
            let c1 = i < a.count ? a[i] : 0
            let c2 = i < b.count ? b[i] : 0
            if c1 < c2 { return true }
            if c1 > c2 { return false }
        }
        return false
    }

    private nonisolated static func parsedComponents(from raw: String) -> [Int]? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        var components: [Int] = []
        components.reserveCapacity(parts.count)
        for part in parts {
            guard !part.isEmpty,
                  part.allSatisfy({ $0 >= "0" && $0 <= "9" }),
                  let value = Int(part) else {
                return nil
            }
            components.append(value)
        }
        return components
    }
}
