import UIKit
internal import SwiftUI
import Foundation
import Observation
import SwiftData

/// Single source of truth for app-wide state.
@Observable
final class AppState {
    static let xpPerMinute = 10
    static let pendingLocalWipeKey = "yoga_pending_local_wipe_v1"

    private static let weekdayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = AppLanguageManager.formattingLocale
        fmt.dateFormat = "ccc"
        return fmt
    }()

    // MARK: Persisted progress
    var hasCompletedOnboarding: Bool = false
    var earnedAchievements: [String] = []
    var completedMinutes: Int = 0
    var streakDays: Int = 0
    var lastSessionDate: Date?
    var moodKey: String = "mood.calm"
    var journalEntries: [JournalEntry] = []
    var sessions: [SessionRecord] = []
    var totalXP: Int = 0
    var lastSessionScore: Int = 0
    var onboardingLevelKey: String = "onb.level.beginner"
    var onboardingGoalKey: String = "onb.goal.flexibility"
    var completedQuestKeys: [String] = []

    // MARK: Personalization profile
    var focusAreaKeys: [String] = []
    var weeklyTargetDays: Int = 3
    var preferredTimeKey: String = "onb.time.morning"
    var sessionLengthMinutes: Int = 10

    // MARK: Transient UI state (not persisted)
    var selectedTab: Int = 0
    var activePose: YogaPose?
    var pulseAnimation: Bool = false
    var pendingDeletionResult: YogaCloudDeletionResult?
    var pendingDeepLink: YogaDeepLink?
    var todayRootResetCounter: Int = 0

    /// Set by `AuthManager` once Firebase resolves the user.
    var currentUserId: String = "local_user"
    var displayName: String = L("Yogi")

    // MARK: Avatar properties
    var avatarData: Data? {
        didSet {
            if let avatarData {
                if decodedAvatarSource != avatarData {
                    decodedAvatarSource = avatarData
                    avatarImage = UIImage(data: avatarData)
                }
            } else {
                decodedAvatarSource = nil
                avatarImage = nil
            }
        }
    }
    private(set) var avatarImage: UIImage?
    private var decodedAvatarSource: Data?
    var avatarPresetIndex: Int = 0

    let storageKey = "yoga_app_state_v2"
    let defaults: UserDefaults
    let avatarStorage: AvatarStorage
    var modelContext: ModelContext?
    @ObservationIgnored nonisolated(unsafe) var avatarWriteTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, avatarStorage: AvatarStorage = .shared) {
        self.defaults = defaults
        self.avatarStorage = avatarStorage
        load()
        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment
        if args.contains("-reset-onboarding") || env["UITEST_RESET_ONBOARDING"] == "1" {
            hasCompletedOnboarding = false
        } else if args.contains("-skip-onboarding") || env["UITEST_SKIP_ONBOARDING"] == "1" {
            hasCompletedOnboarding = true
        }
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {
        avatarWriteTask?.cancel()
    }

    // MARK: - Display helpers

    var mood: String { L(moodKey) }

    var sessionsThisWeek: Int {
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: Date()) else { return 0 }
        let days = Set(sessions.filter { week.contains($0.date) }.map { cal.startOfDay(for: $0.date) })
        return days.count
    }

    var weeklyGoalProgress: Double {
        weeklyTargetDays > 0 ? min(1, Double(sessionsThisWeek) / Double(weeklyTargetDays)) : 0
    }

    var practicedToday: Bool {
        guard let last = lastSessionDate else { return false }
        return Calendar.current.isDate(last, inSameDayAs: Date())
    }

    var daysSinceLastSession: Int? {
        guard let last = lastSessionDate else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: Date())).day
    }

    // MARK: - Level / XP

    var level: Int { max(1, Int((Double(totalXP) / 100.0).squareRoot()) + 1) }

    private func xpFloor(forLevel level: Int) -> Int {
        let n = max(0, level - 1)
        return n * n * 100
    }

    var xpIntoLevel: Int { totalXP - xpFloor(forLevel: level) }
    var xpForNextLevel: Int { xpFloor(forLevel: level + 1) - xpFloor(forLevel: level) }

    var levelProgress: Double {
        xpForNextLevel > 0 ? min(1, Double(xpIntoLevel) / Double(xpForNextLevel)) : 0
    }

    var weeklyActivity: [(label: String, minutes: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        Self.weekdayFormatter.locale = AppLanguageManager.formattingLocale
        return (0..<7).reversed().compactMap { offset -> (label: String, minutes: Int)? in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let minutes = sessions
                .filter { cal.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 + $1.durationMinutes }
            return (Self.weekdayFormatter.string(from: day).localizedCapitalized, minutes)
        }
    }

    // MARK: - Mutations

    func popTodayToRoot() {
        todayRootResetCounter += 1
    }

    func completeOnboarding(
        levelKey: String? = nil,
        goalKey: String? = nil,
        focusAreas: [String]? = nil,
        weeklyTarget: Int? = nil,
        preferredTime: String? = nil,
        sessionLength: Int? = nil
    ) {
        hasCompletedOnboarding = true
        if let levelKey { onboardingLevelKey = levelKey }
        if let goalKey { onboardingGoalKey = goalKey }
        if let focusAreas { focusAreaKeys = focusAreas }
        if let weeklyTarget { weeklyTargetDays = weeklyTarget }
        if let preferredTime { preferredTimeKey = preferredTime }
        if let sessionLength { sessionLengthMinutes = sessionLength }
        if let pendingDeepLink {
            routeTab(for: pendingDeepLink)
        }
        persist()
        refreshReminders()
    }

    func unlockAchievement(_ key: String, persistAndNotify: Bool = true) {
        guard !earnedAchievements.contains(key) else { return }
        earnedAchievements.append(key)
        AnalyticsManager.shared.log(event: "achievement_unlocked", parameters: ["key": key])
        if persistAndNotify {
            YogaAudioEngine.shared.playSFX(.trophyUnlock)
            HapticsManager.shared.playSuccess()
            persist()
        }
    }

    func isQuestCompleted(_ keyPrefix: String) -> Bool {
        completedQuestKeys.contains(keyPrefix)
    }

    func markQuestCompleted(_ keyPrefix: String) {
        guard !completedQuestKeys.contains(keyPrefix) else { return }
        completedQuestKeys.append(keyPrefix)
        persist()
    }

    func normalizeStreakIfExpired(referenceDate: Date = Date()) {
        guard streakDays > 0, let last = lastSessionDate else { return }
        let cal = Calendar.current
        let diff = cal.dateComponents(
            [.day],
            from: cal.startOfDay(for: last),
            to: cal.startOfDay(for: referenceDate)
        ).day ?? 0
        if diff > 1 {
            streakDays = 0
            persist()
            if defaults === UserDefaults.standard && (completedMinutes > 0 || totalXP > 0) {
                FirebaseManager.shared.saveUserStats(
                    userId: currentUserId,
                    name: displayName,
                    minutes: completedMinutes,
                    streak: streakDays,
                    xp: totalXP,
                    level: level
                )
            }
        }
    }

    func completeSession(
        minutes: Int,
        poseKey: String? = nil,
        poseKeys: [String]? = nil,
        accuracy: Double? = nil
    ) {
        let awarded = max(0, minutes)
        guard awarded > 0 else { return }
        let normalizedKeys = poseKeys?.filter { !$0.isEmpty }
        let primaryPoseKey = poseKey ?? normalizedKeys?.first
        completedMinutes += awarded
        let record = SessionRecord(
            durationMinutes: awarded,
            poseKey: primaryPoseKey,
            poseKeys: normalizedKeys,
            accuracy: accuracy
        )
        sessions.append(record)
        if let modelContext {
            modelContext.insert(
                SessionRecordModel(
                    recordId: record.id,
                    date: record.date,
                    durationMinutes: awarded,
                    poseKey: primaryPoseKey,
                    poseKeys: normalizedKeys ?? (primaryPoseKey.map { [$0] } ?? []),
                    accuracy: accuracy
                )
            )
            saveModelContext(modelContext)
        }

        let previousStage = SanctuaryStage.stage(forXP: totalXP)
        let accuracyBonus = Int((accuracy ?? 0) * 20)
        totalXP += awarded * Self.xpPerMinute + accuracyBonus
        syncSanctuaryXP()
        if let accuracy {
            lastSessionScore = Int(accuracy * 100)
        }

        updateStreak()
        pulseAnimation.toggle()
        notifySessionRewards(previousStage: previousStage)

        AnalyticsManager.shared.log(
            event: "session_complete",
            parameters: [
                "minutes": awarded,
                "pose": primaryPoseKey ?? "free",
                "accuracy": Int((accuracy ?? 0) * 100)
            ]
        )
        FirebaseManager.shared.saveUserStats(
            userId: currentUserId,
            name: displayName,
            minutes: completedMinutes,
            streak: streakDays,
            xp: totalXP,
            level: level
        )
        if defaults === UserDefaults.standard {
            let end = record.date
            let sessionId = record.id
            Task {
                await HealthKitManager.shared.recordCompletedPractice(
                    minutes: awarded,
                    poseKey: primaryPoseKey,
                    sessionId: sessionId,
                    endDate: end
                )
            }
            AppReviewManager.shared.recordCompletedSession()
        }
        persist()
        refreshReminders()
    }

    private func updateStreak() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        if let last = lastSessionDate {
            let lastDay = cal.startOfDay(for: last)
            if cal.isDate(lastDay, inSameDayAs: today) {
                // already counted today
            } else if let yesterday = cal.date(byAdding: .day, value: -1, to: today),
                      cal.isDate(lastDay, inSameDayAs: yesterday) {
                streakDays += 1
            } else {
                streakDays = 1
            }
        } else {
            streakDays = 1
        }
        lastSessionDate = today
    }

    func updateProfile(name: String, avatarData: Data?, avatarPresetIndex: Int, predecodedImage: UIImage? = nil) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
        self.displayName = trimmed.isEmpty ? L("Yogi") : trimmed
        if let predecodedImage, let avatarData {
            self.decodedAvatarSource = avatarData
            self.avatarImage = predecodedImage
        }
        self.avatarData = avatarData
        self.avatarPresetIndex = avatarPresetIndex
        if defaults === UserDefaults.standard {
            avatarWriteTask?.cancel()
            let storage = avatarStorage
            avatarWriteTask = Task.detached(priority: .utility) {
                guard !Task.isCancelled else { return }
                _ = storage.save(avatarData)
            }
        } else {
            avatarStorage.save(avatarData)
        }
        persist()
        if completedMinutes > 0 || totalXP > 0 {
            FirebaseManager.shared.saveUserStats(
                userId: currentUserId,
                name: displayName,
                minutes: completedMinutes,
                streak: streakDays,
                xp: totalXP,
                level: level
            )
        }
    }

    func addEntry(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let entry = JournalEntry(text: trimmed)
        journalEntries.insert(entry, at: 0)
        if let modelContext {
            modelContext.insert(
                JournalEntryModel(
                    entryId: entry.id,
                    date: entry.date,
                    text: trimmed,
                    moodKey: moodKey
                )
            )
            saveModelContext(modelContext)
        }
        unlockAchievement("achievement.journal_entry")
        persist()
    }

    func updateMoodKey(_ newKey: String) {
        moodKey = newKey
        persist()
    }

    func refreshReminders() {
        guard hasCompletedOnboarding, defaults === UserDefaults.standard else { return }
        NotificationManager.shared.refreshSchedules(
            sessions: sessions,
            streakDays: streakDays,
            practicedToday: practicedToday,
            preferredTimeKey: preferredTimeKey
        )
    }

    func setDecodedAvatarIfUnchanged(data: Data?, image: UIImage?) {
        guard avatarData == nil, let data else { return }
        decodedAvatarSource = data
        avatarImage = image
        avatarData = data
    }
}
