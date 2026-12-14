internal import SwiftUI
import SwiftData

#if canImport(FirebaseCore)
import FirebaseCore
#endif

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        true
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
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer

    init() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        CrashlyticsBootstrap.configure()
        #endif

        do {
            modelContainer = try YogaModelContainer.makeContainer()
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error.localizedDescription)")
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
                        scenePhase: scenePhase
                    )
                }
            }
            .environment(themeManager)
            .environment(audioEngine)
            .environment(aiProxy)
            .preferredColorScheme(themeManager.preferredColorScheme)
            .onChange(of: scenePhase) { _, newPhase in
                audioEngine.handleScenePhase(newPhase)
            }
            .task {
                await versionManager.checkForUpdates()
            }
        }
        .modelContainer(modelContainer)
    }
}

private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    let app: AppState
    let authManager: AuthManager
    let versionManager: VersionManager
    let scenePhase: ScenePhase

    var body: some View {
        @Bindable var versionManager = versionManager
        ContentView()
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
                Button("Update Now") { versionManager.openAppStore() }
                Button("Later", role: .cancel) {
                    versionManager.hasDismissedSoftUpdate = true
                }
            } message: {
                Text(L("update.soft.body"))
            }
            .onAppear {
                app.attachModelContext(modelContext)
                authManager.ensureSignedInAnonymously()
                app.refreshReminders()
            }
            .onChange(of: authManager.currentUserId) { _, newValue in
                app.currentUserId = newValue
                AnalyticsManager.shared.setUser(id: newValue)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    authManager.ensureSignedInAnonymously()
                    app.refreshReminders()
                    app.syncWidgetSnapshot()
                    Task { await versionManager.checkForUpdates() }
                }
            }
    }
}
