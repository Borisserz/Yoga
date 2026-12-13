import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

enum CrashlyticsBootstrap {
    /// Call immediately after `FirebaseApp.configure()`.
    static func configure() {
        #if canImport(FirebaseCrashlytics)
        let crashlytics = Crashlytics.crashlytics()
        #if DEBUG
        // Keep debug noise down; still allow manual `record(error:)`.
        crashlytics.setCrashlyticsCollectionEnabled(false)
        #else
        crashlytics.setCrashlyticsCollectionEnabled(true)
        #endif
        crashlytics.log("Yoga Coach & relax Crashlytics configured")
        #endif
    }
}
