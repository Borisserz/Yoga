internal import SwiftUI
import SwiftData
import UserNotifications

#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseAppCheck)
import FirebaseAppCheck
#endif

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var pendingNotificationDeepLink: YogaDeepLink?
    var onDeepLink: ((YogaDeepLink) -> Void)?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func deliverDeepLink(_ link: YogaDeepLink) {
        if let onDeepLink {
            onDeepLink(link)
        } else {
            pendingNotificationDeepLink = link
        }
    }

    func consumePendingNotificationDeepLink() -> YogaDeepLink? {
        defer { pendingNotificationDeepLink = nil }
        return pendingNotificationDeepLink
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard let link = NotificationManager.deepLink(from: response.notification.request.content.userInfo) else {
            return
        }
        await MainActor.run {
            self.deliverDeepLink(link)
        }
    }
}

@main
struct YogaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    @State private var app: AppState
    @State private var authManager: AuthManager
    @State private var versionManager = VersionManager.shared
    @State private var themeManager = ThemeManager.shared
    @State private var audioEngine = YogaAudioEngine.shared
    @State private var aiProxy = AIProxyService.shared
    @State private var languageManager = AppLanguageManager.shared
    @State private var networkMonitor = NetworkMonitor.shared
    @State private var circadianReferenceDate = Date()
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer
    private let isUsingInMemoryStore: Bool

    init() {
        #if canImport(FirebaseAppCheck)
        AppCheck.setAppCheckProviderFactory(AppCheckFactory())
        #endif
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        CrashlyticsBootstrap.configure()
        #endif

        do {
            modelContainer = try YogaModelContainer.makeContainer()
            isUsingInMemoryStore = false
        } catch {
            AnalyticsManager.shared.record(error: error)
            do {
                modelContainer = try YogaModelContainer.makeContainer(inMemory: true)
                isUsingInMemoryStore = true
            } catch {
                fatalError("Failed to initialize fallback SwiftData ModelContainer: \(error.localizedDescription)")
            }
        }

        _app = State(wrappedValue: AppState())
        _authManager = State(wrappedValue: AuthManager())
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if versionManager.updateRequirement == .hardUpdate {
                    ForceUpdateView()
                } else {
                    RootContainerView(
                        app: app,
                        authManager: authManager,
                        versionManager: versionManager,
                        delegate: delegate,
                        scenePhase: scenePhase,
                        isUsingInMemoryStore: isUsingInMemoryStore
                    )
                }
            }
            .environment(themeManager)
            .environment(audioEngine)
            .environment(aiProxy)
            .environment(languageManager)
            .environment(networkMonitor)
            .environment(\.locale, languageManager.currentLocale)
            .preferredColorScheme(themeManager.circadianColorScheme(at: circadianReferenceDate))
            .onChange(of: scenePhase) { _, newPhase in
                audioEngine.handleScenePhase(newPhase)
                if newPhase == .background {
                    PoseAudioGuidePlayer.shared.stop()
                } else if newPhase == .active {
                    circadianReferenceDate = Date()
                    Task { await versionManager.checkForUpdates() }
                }
            }
            .task {
                await versionManager.checkForUpdates()
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    guard !Task.isCancelled else { break }
                    circadianReferenceDate = Date()
                }
            }
        }
        .modelContainer(modelContainer)
    }
}

private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppLanguageManager.self) private var languageManager
    let app: AppState
    let authManager: AuthManager
    let versionManager: VersionManager
    let delegate: AppDelegate
    let scenePhase: ScenePhase
    let isUsingInMemoryStore: Bool
    @State private var didRunColdLaunchCleanup = false
    @State private var isCompletingLocalWipe = false

    var body: some View {
        @Bindable var versionManager = versionManager
        ContentView()
            .id(languageManager.selectedLanguage)
            .environment(app)
            .environment(authManager)
            .onOpenURL { url in
                if let link = YogaDeepLink.parse(url) {
                    app.handleDeepLink(link)
                }
            }
            .alert(L("update.soft.title"), isPresented: Binding(
                get: {
                    versionManager.updateRequirement == .softUpdate
                        && !versionManager.hasDismissedSoftUpdate
                },
                set: { if !$0 { versionManager.hasDismissedSoftUpdate = true } }
            )) {
                Button(LocalizedStringKey("Update Now")) { versionManager.openAppStore() }
                Button(LocalizedStringKey("Later"), role: .cancel) {
                    versionManager.hasDismissedSoftUpdate = true
                }
            } message: {
                Text(L("update.soft.body"))
            }
            .onAppear {
                app.attachModelContext(modelContext, isInMemory: isUsingInMemoryStore)
                if UserDefaults.standard.bool(forKey: AppState.pendingLocalWipeKey) {
                    isCompletingLocalWipe = true
                    Task { @MainActor in
                        FlexibilitySnapshotStore.shared.deleteAll()
                        NotificationManager.shared.clearYogaNotifications()
                        LiveActivityManager.shared.endAllIfNeeded()
                        AnalyticsManager.shared.resetAnalyticsData()
                        authManager.signOut()
                        await FirebaseManager.shared.clearOfflineFirestoreCache()
                        app.reset()
                        isCompletingLocalWipe = false
                        if app.hasCompletedOnboarding {
                            authManager.ensureSignedInAnonymously()
                        }
                    }
                } else {
                    app.normalizeStreakIfExpired()
                    if app.hasCompletedOnboarding {
                        authManager.ensureSignedInAnonymously()
                    }
                }
                if !didRunColdLaunchCleanup {
                    didRunColdLaunchCleanup = true
                    LiveActivityManager.shared.endAllIfNeeded()
                }
                delegate.onDeepLink = { link in
                    app.handleDeepLink(link)
                }
                if let pending = delegate.consumePendingNotificationDeepLink() {
                    app.handleDeepLink(pending)
                }
                app.refreshReminders()
            }
            .onChange(of: app.hasCompletedOnboarding) { _, completed in
                if completed && !isCompletingLocalWipe {
                    authManager.ensureSignedInAnonymously()
                }
            }
            .onChange(of: authManager.currentUserId, initial: true) { _, newValue in
                app.currentUserId = newValue
                AnalyticsManager.shared.setUser(id: newValue)
                if !isCompletingLocalWipe,
                   !newValue.isEmpty,
                   newValue != "Unknown",
                   newValue != "local_user",
                   app.completedMinutes > 0 || app.totalXP > 0 {
                    FirebaseManager.shared.saveUserStats(
                        userId: newValue,
                        name: app.displayName,
                        minutes: app.completedMinutes,
                        streak: app.streakDays,
                        xp: app.totalXP,
                        level: app.level
                    )
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    app.normalizeStreakIfExpired()
                    if app.hasCompletedOnboarding && !isCompletingLocalWipe {
                        authManager.ensureSignedInAnonymously()
                    }
                    app.refreshReminders()
                    app.syncWidgetSnapshot()
                }
            }
    }
}
