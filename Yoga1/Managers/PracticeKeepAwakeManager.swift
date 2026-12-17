import UIKit

/// Reference-counted screen keep-awake guard for active practice, meditation,
/// breathing, and AI camera sessions.
@MainActor
final class PracticeKeepAwakeManager {
    static let shared = PracticeKeepAwakeManager()

    private var activeTokens: Set<UUID> = []

    private init() {}

    nonisolated deinit {}

    func begin() -> UUID {
        let token = UUID()
        activeTokens.insert(token)
        syncIdleTimer()
        return token
    }

    func end(_ token: UUID?) {
        guard let token else { return }
        if activeTokens.remove(token) != nil {
            syncIdleTimer()
        }
    }

    func setActive(_ isActive: Bool, token: inout UUID?) {
        if isActive {
            if token == nil {
                token = begin()
            }
        } else if let existing = token {
            token = nil
            end(existing)
        }
    }

    private func syncIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = !activeTokens.isEmpty
    }
}
