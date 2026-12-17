import Foundation
import StoreKit
import UIKit

@MainActor
final class AppReviewManager {
    static let shared = AppReviewManager()

    static let appStoreID = "6795662863"
    static let writeReviewURL = URL(string: "https://apps.apple.com/app/id6795662863?action=write-review")
    private static let completedSessionsCountKey = "yoga_review_completed_sessions_v1"
    private static let lastPromptVersionKey = "yoga_last_review_prompt_version_v1"
    private static let pendingReviewPromptKey = "yoga_pending_review_prompt_v1"
    private static let milestones: Set<Int> = [3, 12, 30]

    private let defaults: UserDefaults
    private var delayedPromptTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    nonisolated deinit {}

    func recordCompletedSession() {
        let count = defaults.integer(forKey: Self.completedSessionsCountKey) + 1
        defaults.set(count, forKey: Self.completedSessionsCountKey)
        guard Self.milestones.contains(count) else { return }
        markEligibleIfNeeded()
    }

    func markEligibleIfNeeded() {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let lastVersion = defaults.string(forKey: Self.lastPromptVersionKey) ?? ""
        guard !currentVersion.isEmpty, currentVersion != lastVersion else { return }
        defaults.set(true, forKey: Self.pendingReviewPromptKey)
    }

    func requestReviewIfPending() {
        guard defaults.bool(forKey: Self.pendingReviewPromptKey) else { return }
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let lastVersion = defaults.string(forKey: Self.lastPromptVersionKey) ?? ""
        guard !currentVersion.isEmpty, currentVersion != lastVersion else {
            defaults.set(false, forKey: Self.pendingReviewPromptKey)
            return
        }

        delayedPromptTask?.cancel()
        delayedPromptTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            guard let windowScene = UIApplication.shared.connectedScenes
                .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else {
                return
            }
            AppStore.requestReview(in: windowScene)
            self.defaults.set(currentVersion, forKey: Self.lastPromptVersionKey)
            self.defaults.set(false, forKey: Self.pendingReviewPromptKey)
        }
    }

    func reset() {
        delayedPromptTask?.cancel()
        delayedPromptTask = nil
        defaults.removeObject(forKey: Self.completedSessionsCountKey)
        defaults.removeObject(forKey: Self.lastPromptVersionKey)
        defaults.removeObject(forKey: Self.pendingReviewPromptKey)
    }
}
