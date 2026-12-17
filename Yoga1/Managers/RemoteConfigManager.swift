import Foundation

#if canImport(FirebaseRemoteConfig)
import FirebaseRemoteConfig
#endif

/// Yoga-prefixed Remote Config keys (shared Firebase project with sister apps).
///
/// Console keys:
/// - `yoga_minimum_ios_version` — hard gate (e.g. `1.0.1`)
/// - `yoga_recommended_ios_version` — soft prompt (e.g. `1.0.2`)
/// - `yoga_app_store_url` — App Store product URL once the app is live
/// - `yoga_ai_proxy_url` — optional HTTPS Cloud Functions override for `yogaAiProxy`
/// - `yoga_ai_enabled` — boolean kill switch for Cloud AI (`true` by default)
actor RemoteConfigManager {
    static let shared = RemoteConfigManager()

    #if canImport(FirebaseRemoteConfig)
    private let remoteConfig = RemoteConfig.remoteConfig()
    #endif
    private var inFlightFetch: Task<Void, Never>?

    private init() {
        #if canImport(FirebaseRemoteConfig)
        let settings = RemoteConfigSettings()
        #if DEBUG
        settings.minimumFetchInterval = 0
        #else
        settings.minimumFetchInterval = 3600
        #endif
        remoteConfig.configSettings = settings
        remoteConfig.setDefaults([
            "yoga_minimum_ios_version": NSString(string: ""),
            "yoga_recommended_ios_version": NSString(string: ""),
            "yoga_app_store_url": NSString(string: ""),
            "yoga_ai_proxy_url": NSString(string: ""),
            "yoga_ai_enabled": NSNumber(value: true)
        ])
        #endif
    }

    func fetchCloudValues(force: Bool = false) async {
        if let inFlightFetch {
            await inFlightFetch.value
            return
        }

        let task = Task {
            #if canImport(FirebaseRemoteConfig)
            do {
                if force {
                    _ = try await remoteConfig.fetch(withExpirationDuration: 0)
                    _ = try await remoteConfig.activate()
                } else {
                    _ = try await remoteConfig.fetchAndActivate()
                }
            } catch {
                #if DEBUG
                print("☁️ Remote Config fetch failed: \(error.localizedDescription)")
                #endif
                AnalyticsManager.shared.record(error: error)
            }
            #endif
        }
        inFlightFetch = task
        await task.value
        inFlightFetch = nil
    }

    func getString(forKey key: String) -> String {
        #if canImport(FirebaseRemoteConfig)
        return remoteConfig.configValue(forKey: key).stringValue
        #else
        return ""
        #endif
    }

    func getBool(forKey key: String, defaultValue: Bool = false) -> Bool {
        #if canImport(FirebaseRemoteConfig)
        let value = remoteConfig.configValue(forKey: key)
        guard value.source != .static else { return defaultValue }
        return value.boolValue
        #else
        return defaultValue
        #endif
    }

    var minimumAppVersion: String { getString(forKey: "yoga_minimum_ios_version") }
    var recommendedAppVersion: String { getString(forKey: "yoga_recommended_ios_version") }
    var appStoreURLString: String { getString(forKey: "yoga_app_store_url") }
    var aiProxyURLString: String { getString(forKey: "yoga_ai_proxy_url") }
    var isCloudAIEnabled: Bool { getBool(forKey: "yoga_ai_enabled", defaultValue: true) }
}
