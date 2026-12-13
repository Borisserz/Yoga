import Foundation
import Observation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif
#if canImport(FirebaseFunctions)
import FirebaseFunctions
#endif

// MARK: - Leaderboard model

/// A single ranked competitor on the community leaderboard.
struct LeaderboardEntry: Identifiable, Hashable, Sendable {
    let id: String          // user id
    let name: String
    let minutes: Int
    let streak: Int
    let xp: Int
    let level: Int

    init(id: String, name: String, minutes: Int, streak: Int, xp: Int, level: Int) {
        self.id = id
        self.name = name
        self.minutes = minutes
        self.streak = streak
        self.xp = xp
        self.level = level
    }
}

/// Outcome of a leaderboard fetch — surfaces success, empty, error, or offline to the UI.
struct LeaderboardFetchResult: Sendable {
    enum Status: Sendable, Equatable {
        case success
        /// Firestore returned no remote documents (may still include current user via merge).
        case empty
        case failed(message: String)
        /// FirebaseFirestore not linked — local-only standings, not live community data.
        case unavailable
    }

    let entries: [LeaderboardEntry]
    let status: Status
}

/// Outcome of the server-authorized deletion of Yoga cloud data.
enum YogaCloudDeletionResult: Sendable, Equatable {
    case deleted
    case failed(message: String)
    case unavailable
}

extension YogaCloudDeletionResult {
    var localizedMessage: String {
        switch self {
        case .deleted:
            return String(
                localized: """
                Your Yoga leaderboard entry and Yoga cloud statistics were deleted. \
                Local data and reminders were cleared. Data from other apps was not affected.
                """
            )
        case .failed(let message):
            return L("Data was not deleted: %@ Check your connection and try again.", message)
        case .unavailable:
            return String(
                localized: "Local data and reminders were cleared, but Yoga cloud deletion is currently unavailable."
            )
        }
    }
}

/// Scope of the leaderboard / challenge ranking.
enum LeaderboardScope: String, CaseIterable, Identifiable, Sendable {
    case minutes
    case streak
    case xp

    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .minutes: return L("scope.minutes")
        case .streak:  return L("scope.streak")
        case .xp:      return L("scope.xp")
        }
    }

    /// Firestore field this scope orders by.
    var field: String {
        switch self {
        case .minutes: return "totalMinutes"
        case .streak:  return "currentStreak"
        case .xp:      return "totalXP"
        }
    }
}

@Observable
final class FirebaseManager {
    static let shared = FirebaseManager()

    init() {}

    // MARK: - Write

    /// Upserts the player's stats into Yoga-owned Firestore collections only.
    func saveUserStats(userId: String,
                              name: String,
                              minutes: Int,
                              streak: Int,
                              xp: Int,
                              level: Int) {
        guard !userId.isEmpty && userId != "Unknown" else { return }

        #if canImport(FirebaseFirestore)
        let db = Firestore.firestore()
        let payload: [String: Any] = [
            "displayName": name,
            "totalMinutes": minutes,
            "currentStreak": streak,
            "totalXP": xp,
            "level": level,
            "lastUpdated": FieldValue.serverTimestamp()
        ]
        db.collection("yoga_users").document(userId).setData(payload, merge: true)
        db.collection("yoga_leaderboard").document(userId).setData(payload, merge: true) { error in
            if let error = error {
                print("Error saving leaderboard entry: \(error.localizedDescription)")
            } else {
                print("Successfully synced leaderboard entry.")
            }
        }
        #else
        #if DEBUG
        print("FirebaseFirestore not linked — stats kept locally only for \(name).")
        #endif
        #endif
    }

    /// Calls the Yoga-only backend deletion endpoint. It never deletes the shared Firebase Auth user.
    func deleteYogaCloudData() async -> YogaCloudDeletionResult {
        #if canImport(FirebaseFunctions)
        do {
            _ = try await Functions.functions()
                .httpsCallable("yogaDeleteUserData")
                .call()
            return .deleted
        } catch {
            return .failed(message: Self.friendlyDeletionErrorMessage(from: error))
        }
        #else
        return .unavailable
        #endif
    }

    // MARK: - Read

    /// Fetches the top competitors for a scope. Surfaces empty/error/unavailable instead of silent mock data.
    func fetchLeaderboard(scope: LeaderboardScope,
                                 limit: Int = 25,
                                 currentUser: LeaderboardEntry? = nil) async -> LeaderboardFetchResult {
        #if canImport(FirebaseFirestore)
        let db = Firestore.firestore()
        do {
            let snapshot = try await db.collection("yoga_leaderboard")
                .order(by: scope.field, descending: true)
                .limit(to: limit)
                .getDocuments()

            let entries: [LeaderboardEntry] = snapshot.documents.compactMap { doc in
                let data = doc.data()
                return LeaderboardEntry(
                    id: doc.documentID,
                    name: data["displayName"] as? String ?? "Yogi",
                    minutes: data["totalMinutes"] as? Int ?? 0,
                    streak: data["currentStreak"] as? Int ?? 0,
                    xp: data["totalXP"] as? Int ?? 0,
                    level: data["level"] as? Int ?? 1
                )
            }

            let merged = merge(entries, with: currentUser, scope: scope, limit: limit)
            if snapshot.documents.isEmpty {
                return LeaderboardFetchResult(entries: merged, status: .empty)
            }
            return LeaderboardFetchResult(entries: merged, status: .success)
        } catch {
            // Surface a readable message to UI (no silent mock peers).
            let fallback = currentUser.map { [$0] } ?? []
            let friendly = Self.friendlyFetchErrorMessage(from: error)
            return LeaderboardFetchResult(
                entries: fallback,
                status: .failed(message: friendly)
            )
        }
        #else
        // No Firestore SDK — show only the current user, never fake community peers.
        let local = merge([], with: currentUser, scope: scope, limit: limit)
        return LeaderboardFetchResult(entries: local, status: .unavailable)
        #endif
    }

    /// Maps low-level Firestore/network errors into short UI copy (WorkoutTracker/FoodTracker style).
    private static func friendlyFetchErrorMessage(from error: Error) -> String {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            return "Check your connection and try again."
        }
        let raw = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty {
            return "Something went wrong. Please try again."
        }
        return raw
    }

    private static func friendlyDeletionErrorMessage(from error: Error) -> String {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            return "Check your connection and try again."
        }
        let raw = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "Yoga cloud data could not be deleted. Please try again." : raw
    }

    /// Inserts/refreshes the current user into the list and re-sorts by scope.
    private func merge(_ entries: [LeaderboardEntry],
                       with currentUser: LeaderboardEntry?,
                       scope: LeaderboardScope,
                       limit: Int) -> [LeaderboardEntry] {
        var combined = entries
        if let me = currentUser {
            combined.removeAll { $0.id == me.id }
            combined.append(me)
        }
        let sorted = combined.sorted { lhs, rhs in
            switch scope {
            case .minutes: return lhs.minutes > rhs.minutes
            case .streak:  return lhs.streak > rhs.streak
            case .xp:      return lhs.xp > rhs.xp
            }
        }
        return Array(sorted.prefix(limit))
    }
}
