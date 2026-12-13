internal import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var app

    init() {}

    var body: some View {
        ZStack {
            if !app.hasCompletedOnboarding {
                OnboardingFlowView()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                MainTabView()
                    .transition(.opacity)
            }
        }
        .animation(.default, value: app.hasCompletedOnboarding)
        .alert(
            "Yoga data deletion",
            isPresented: Binding(
                get: { app.pendingDeletionResult != nil },
                set: { if !$0 { app.pendingDeletionResult = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                app.pendingDeletionResult = nil
            }
        } message: {
            Text((app.pendingDeletionResult ?? .unavailable).localizedMessage)
        }
    }
}
