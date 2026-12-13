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
            Text(deletionMessage(for: app.pendingDeletionResult))
        }
    }

    private func deletionMessage(for outcome: YogaCloudDeletionResult?) -> String {
        switch outcome {
        case .deleted:
            return String(
                localized: "Your Yoga leaderboard entry and Yoga cloud statistics were deleted. Local data and reminders were cleared. Data from other apps was not affected."
            )
        case .failed(let message):
            return L("Data was not deleted: %@ Check your connection and try again.", message)
        case .unavailable, nil:
            return String(localized: "Local data and reminders were cleared, but Yoga cloud deletion is currently unavailable.")
        }
    }
}
