internal import SwiftUI
import SwiftData

#if canImport(FirebaseCore)
import FirebaseCore
#endif

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        return true
    }
}

@main
struct YogaEpicApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    @State private var app: AppState
    @State private var authManager: AuthManager
    @State private var versionManager = VersionManager.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if canImport(FirebaseCore)
        // Configure Firebase before any @State property that relies on it is initialized
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        CrashlyticsBootstrap.configure()
        #endif

        _app = State(wrappedValue: AppState())
        _authManager = State(wrappedValue: AuthManager())
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if versionManager.updateRequirement == .hardUpdate {
                    ForceUpdateView()
                } else {
                    ContentView()
                        .environment(app)
                        .environment(authManager)
                        .preferredColorScheme(.dark)
                        .alert(L("update.soft.title"), isPresented: Binding(
                            get: {
                                versionManager.updateRequirement == .softUpdate
                                    && !versionManager.hasDismissedSoftUpdate
                            },
                            set: { if !$0 { versionManager.hasDismissedSoftUpdate = true } }
                        )) {
                            Button("Update Now") { versionManager.openAppStore() }
                            Button("Later", role: .cancel) {
                                versionManager.hasDismissedSoftUpdate = true
                            }
                        } message: {
                            Text(L("update.soft.body"))
                        }
                        .onAppear {
                            if !app.hasCompletedOnboarding {
                                authManager.signInAnonymously()
                            }
                            app.refreshReminders()
                        }
                        .onChange(of: authManager.currentUserId) { _, newValue in
                            app.currentUserId = newValue
                            AnalyticsManager.shared.setUser(id: newValue)
                        }
                        .onChange(of: scenePhase) { _, newPhase in
                            if newPhase == .active {
                                app.refreshReminders()
                                Task { await versionManager.checkForUpdates() }
                            }
                        }
                }
            }
            .task {
                await versionManager.checkForUpdates()
            }
        }
        .modelContainer(for: [YogaCourse.self, CourseDay.self])
    }
}
