internal import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingDeletionAlert = false

    init() {}

    var body: some View {
        ZStack {
            if !app.hasCompletedOnboarding {
                OnboardingFlowView()
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            } else {
                MainTabView()
                    .transition(.opacity)
            }
        }
        .animation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion), value: app.hasCompletedOnboarding)
        .onChange(of: app.pendingDeletionResult != nil) { _, hasResult in
            showingDeletionAlert = hasResult
        }
        .onAppear {
            showingDeletionAlert = app.pendingDeletionResult != nil
        }
        .alert("Yoga data deletion", isPresented: $showingDeletionAlert) {
            Button("OK", role: .cancel) {
                app.pendingDeletionResult = nil
            }
        } message: {
            Text((app.pendingDeletionResult ?? .unavailable).localizedMessage)
        }
    }
}
