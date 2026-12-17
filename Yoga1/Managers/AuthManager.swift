import Foundation
internal import SwiftUI
import Observation

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

/// Deduplicates concurrent Firebase anonymous sign-ins across managers and cold-start hooks.
actor AnonymousAuthCoordinator {
    static let shared = AnonymousAuthCoordinator()
    private var inFlightTask: Task<Void, Never>?

    func ensureSignedIn() async {
        #if canImport(FirebaseAuth)
        let alreadySignedIn = await MainActor.run { Auth.auth().currentUser != nil }
        if alreadySignedIn { return }

        if let existing = inFlightTask {
            await existing.value
            return
        }

        let task = Task<Void, Never> {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                Task { @MainActor in
                    guard Auth.auth().currentUser == nil else {
                        continuation.resume()
                        return
                    }
                    Auth.auth().signInAnonymously { _, error in
                        if let error {
                            AnalyticsManager.shared.record(error: error)
                            #if DEBUG
                            print("Error signing in anonymously: \(error.localizedDescription)")
                            #endif
                        }
                        continuation.resume()
                    }
                }
            }
        }
        inFlightTask = task
        await task.value
        inFlightTask = nil
        #endif
    }
}

@Observable
final class AuthManager {
    var isAnonymous: Bool = true
    var isAuthenticated: Bool = false
    var currentUserId: String = "Unknown"

    private var isSigningIn = false
    #if canImport(FirebaseAuth)
    @ObservationIgnored nonisolated(unsafe) private var authHandle: AuthStateDidChangeListenerHandle?
    #endif

    init() {
        #if canImport(FirebaseAuth)
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            guard let self = self else { return }
            self.isAnonymous = user?.isAnonymous ?? true
            self.isAuthenticated = user != nil && !(user?.isAnonymous ?? true)
            self.currentUserId = user?.uid ?? "Unknown"
        }
        #else
        // Local-only build without FirebaseAuth — stay anonymous, never invent a signed-in account.
        self.isAnonymous = true
        self.isAuthenticated = false
        self.currentUserId = "local_user"
        #endif
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {
        #if canImport(FirebaseAuth)
        if let authHandle {
            Auth.auth().removeStateDidChangeListener(authHandle)
        }
        #endif
    }

    func signInAnonymously() {
        #if canImport(FirebaseAuth)
        guard !isSigningIn, Auth.auth().currentUser == nil else { return }
        isSigningIn = true
        Task { [weak self] in
            await AnonymousAuthCoordinator.shared.ensureSignedIn()
            await MainActor.run { [weak self] in
                self?.isSigningIn = false
            }
        }
        #else
        #if DEBUG
        print("FirebaseAuth not linked — staying on local_user (no remote auth).")
        #endif
        self.isAuthenticated = false
        self.isAnonymous = true
        self.currentUserId = "local_user"
        #endif
    }

    func ensureSignedInAnonymously() {
        #if canImport(FirebaseAuth)
        if Auth.auth().currentUser == nil {
            signInAnonymously()
        }
        #else
        if currentUserId == "Unknown" || currentUserId.isEmpty {
            currentUserId = "local_user"
        }
        #endif
    }

    func signOut() {
        #if canImport(FirebaseAuth)
        do {
            try Auth.auth().signOut()
        } catch {
            AnalyticsManager.shared.record(error: error)
            #if DEBUG
            print("Error signing out: \(error)")
            #endif
        }
        #else
        self.isAuthenticated = false
        self.isAnonymous = true
        #endif
    }

    /// Signs out and creates a fresh anonymous Firebase session when explicitly requested.
    func startFreshAnonymousSession() async {
        #if canImport(FirebaseAuth)
        do {
            if Auth.auth().currentUser != nil {
                try Auth.auth().signOut()
            }
        } catch {
            AnalyticsManager.shared.record(error: error)
            #if DEBUG
            print("Error signing out before anonymous reset: \(error)")
            #endif
            return
        }

        isSigningIn = true
        await AnonymousAuthCoordinator.shared.ensureSignedIn()
        isSigningIn = false
        #else
        self.isAuthenticated = false
        self.isAnonymous = true
        self.currentUserId = "local_user"
        #endif
    }
}
