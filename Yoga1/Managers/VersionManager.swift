import Foundation
import UIKit
internal import SwiftUI

@MainActor
@Observable
final class VersionManager {
    static let shared = VersionManager()
    static let fallbackAppStoreURLString = "https://apps.apple.com/app/yoga-coach-relax/id6795662863"

    enum UpdateRequirement: Equatable {
        case hardUpdate
        case softUpdate
        case noUpdate
    }

    var updateRequirement: UpdateRequirement = .noUpdate
    var hasDismissedSoftUpdate = false
    var appStoreURL: URL?

    private init() {}

    func checkForUpdates() async {
        await RemoteConfigManager.shared.fetchCloudValues()

        let store = await RemoteConfigManager.shared.appStoreURLString
        if let url = URL(string: store), !store.isEmpty {
            appStoreURL = url
        } else {
            appStoreURL = URL(string: Self.fallbackAppStoreURLString)
        }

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

    func openAppStore() {
        guard let url = appStoreURL else { return }
        UIApplication.shared.open(url)
    }

    func evaluate(current: String, minimum: String, recommended: String) -> UpdateRequirement {
        if !minimum.isEmpty && isVersion(current, lessThan: minimum) {
            return .hardUpdate
        }
        if !recommended.isEmpty && isVersion(current, lessThan: recommended) {
            return .softUpdate
        }
        return .noUpdate
    }

    private func isVersion(_ v1: String, lessThan v2: String) -> Bool {
        let a = v1.split(separator: ".").compactMap { Int($0) }
        let b = v2.split(separator: ".").compactMap { Int($0) }
        let n = max(a.count, b.count)
        for i in 0..<n {
            let c1 = i < a.count ? a[i] : 0
            let c2 = i < b.count ? b[i] : 0
            if c1 < c2 { return true }
            if c1 > c2 { return false }
        }
        return false
    }
}
