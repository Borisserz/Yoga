import Foundation

#if canImport(FirebaseRemoteConfig)
import FirebaseRemoteConfig
#endif

/// Yoga-prefixed Remote Config keys (shared Firebase project with sister apps).
///
/// Console keys (String):
/// - `yoga_minimum_ios_version` — hard gate (e.g. `1.0.1`)
/// - `yoga_recommended_ios_version` — soft prompt (e.g. `1.0.2`)
/// - `yoga_app_store_url` — App Store product URL once the app is live
/// - `yoga_ai_proxy_url` — optional HTTPS Cloud Functions override for `yogaAiProxy`
actor RemoteConfigManager {
    static let shared = RemoteConfigManager()

    #if canImport(FirebaseRemoteConfig)
    private let remoteConfig = RemoteConfig.remoteConfig()
    #endif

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
            "yoga_ai_proxy_url": NSString(string: "")
        ])
        #endif
    }

    func fetchCloudValues() async {
        #if canImport(FirebaseRemoteConfig)
        do {
            _ = try await remoteConfig.fetchAndActivate()
        } catch {
            #if DEBUG
            print("☁️ Remote Config fetch failed: \(error.localizedDescription)")
            #endif
            AnalyticsManager.shared.record(error: error)
        }
        #endif
    }

    func getString(forKey key: String) -> String {
        #if canImport(FirebaseRemoteConfig)
        return remoteConfig.configValue(forKey: key).stringValue
        #else
        return ""
        #endif
    }

    var minimumAppVersion: String { getString(forKey: "yoga_minimum_ios_version") }
    var recommendedAppVersion: String { getString(forKey: "yoga_recommended_ios_version") }
    var appStoreURLString: String { getString(forKey: "yoga_app_store_url") }
    var aiProxyURLString: String { getString(forKey: "yoga_ai_proxy_url") }
}
