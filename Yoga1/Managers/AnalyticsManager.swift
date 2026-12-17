import Foundation

#if canImport(FirebaseAnalytics)
import FirebaseAnalytics
#endif
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

/// Thin analytics/crash-reporting facade.
///
/// Compiles whether or not the Firebase SDKs are linked yet: when they are
/// absent, events are simply logged to the console (debug builds only), so the
/// rest of the app can call `AnalyticsManager.shared.log(...)` unconditionally.
nonisolated final class AnalyticsManager: @unchecked Sendable {
    static let shared = AnalyticsManager()
    private init() {}

    func log(event: String, parameters: [String: Any] = [:]) {
        #if canImport(FirebaseAnalytics)
        Analytics.logEvent(event, parameters: parameters)
        #else
        #if DEBUG
        print("📊 [Analytics] \(event) \(parameters)")
        #endif
        #endif
    }

    func setUser(id: String) {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        let isSignedOut = trimmed.isEmpty || trimmed == "Unknown" || trimmed == "local_user"
        #if canImport(FirebaseAnalytics)
        Analytics.setUserID(isSignedOut ? nil : trimmed)
        #endif
        #if canImport(FirebaseCrashlytics)
        Crashlytics.crashlytics().setUserID(isSignedOut ? "" : trimmed)
        #endif
    }

    func resetAnalyticsData() {
        #if canImport(FirebaseAnalytics)
        Analytics.resetAnalyticsData()
        #endif
    }

    func record(error: Error) {
        #if canImport(FirebaseCrashlytics)
        Crashlytics.crashlytics().record(error: error)
        #else
        #if DEBUG
        print("⚠️ [Crashlytics] \(error.localizedDescription)")
        #endif
        #endif
    }
}
