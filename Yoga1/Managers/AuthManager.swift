import Foundation
internal import SwiftUI
import Observation

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

@Observable
final class AuthManager {
    var isAnonymous: Bool = true
    var isAuthenticated: Bool = false
    var currentUserId: String = "Unknown"
    
    init() {
        #if canImport(FirebaseAuth)
        _ = Auth.auth().addStateDidChangeListener { [weak self] _, user in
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
    nonisolated deinit {}

    func signInAnonymously() {
        #if canImport(FirebaseAuth)
        Auth.auth().signInAnonymously { _, error in
            if let error = error {
                print("Error signing in anonymously: \(error.localizedDescription)")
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
            print("Error signing out: \(error)")
        }
        #else
        self.isAuthenticated = false
        self.isAnonymous = true
        #endif
    }

    /// Replaces only this device's Firebase session. The shared Firebase Auth user is not deleted.
    func startFreshAnonymousSession() async {
        #if canImport(FirebaseAuth)
        do {
            try Auth.auth().signOut()
        } catch {
            print("Error signing out before anonymous reset: \(error)")
            return
        }

        await withCheckedContinuation { continuation in
            Auth.auth().signInAnonymously { _, error in
                if let error {
                    print("Error creating fresh anonymous session: \(error.localizedDescription)")
                }
                continuation.resume()
            }
        }
        #else
        self.isAuthenticated = false
        self.isAnonymous = true
        self.currentUserId = "local_user"
        #endif
    }
}
