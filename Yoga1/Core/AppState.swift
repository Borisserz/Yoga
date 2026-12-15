internal import SwiftUI
import Foundation
import Observation
import SwiftData

/// Single source of truth for app-wide state.
///
/// Replaces the previous split between `YogaAppState` (an `ObservableObject`)
/// and `AppStateManager` (an `@Observable`). All progress is now persisted, so
/// streaks, minutes, journal entries and achievements survive app restarts.
@Observable
final class AppState {

    // MARK: Persisted progress
    var hasCompletedOnboarding: Bool = false
    var earnedAchievements: [String] = []          // achievement keys
    var completedMinutes: Int = 0
    var streakDays: Int = 0
    var lastSessionDate: Date?
    var moodKey: String = "mood.calm"
    var journalEntries: [JournalEntry] = []
    var sessions: [SessionRecord] = []
    var totalXP: Int = 0
    var lastSessionScore: Int = 0          // 0...100, from the most recent AI session
    var onboardingLevelKey: String = "onb.level.beginner"
    var onboardingGoalKey: String = "onb.goal.flexibility"
    /// Stable quest keyPrefixes marked done after a real practiced session.
    var completedQuestKeys: [String] = []

    // MARK: Personalization profile (captured during onboarding)
    /// Focus areas / pain points the user wants to work on (e.g. "onb.focus.back").
    var focusAreaKeys: [String] = []
    /// Target number of practice days per week.
    var weeklyTargetDays: Int = 3
    /// Preferred time of day for practice (e.g. "onb.time.morning").
    var preferredTimeKey: String = "onb.time.morning"
    /// Preferred session length in minutes.
    var sessionLengthMinutes: Int = 10

    // MARK: Transient UI state (not persisted)
    var selectedTab: Int = 0
    var activePose: YogaPose?
    var pulseAnimation: Bool = false
    var pendingDeletionResult: YogaCloudDeletionResult?
    var pendingDeepLink: YogaDeepLink?

    /// Set by `AuthManager` once Firebase resolves the user.
    var currentUserId: String = "local_user"
    var displayName: String = "Yogi"

    // MARK: Avatar properties
    var avatarData: Data?
    var avatarPresetIndex: Int = 0

    private let storageKey = "yoga_app_state_v2"
    private let defaults: UserDefaults
    private let avatarStorage: AvatarStorage
    private var modelContext: ModelContext?

    init(defaults: UserDefaults = .standard, avatarStorage: AvatarStorage = .shared) {
        self.defaults = defaults
        self.avatarStorage = avatarStorage
        load()
        // UI tests can force onboarding or the main shell without walking the 10-step onboarding.
        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment
        if args.contains("-reset-onboarding") || env["UITEST_RESET_ONBOARDING"] == "1" {
            hasCompletedOnboarding = false
        } else if args.contains("-skip-onboarding") || env["UITEST_SKIP_ONBOARDING"] == "1" {
            hasCompletedOnboarding = true
        }
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which aborts in swift_task_deinitOnExecutorImpl on iOS 26.3 Simulator.
    nonisolated deinit {}

    // MARK: - Display helpers

    var mood: String { L(moodKey) }

    /// Distinct days a session was logged in the current calendar week.
    var sessionsThisWeek: Int {
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: Date()) else { return 0 }
        let days = Set(sessions.filter { week.contains($0.date) }.map { cal.startOfDay(for: $0.date) })
        return days.count
    }

    /// 0...1 progress toward this week's practice-day goal.
    var weeklyGoalProgress: Double {
        weeklyTargetDays > 0 ? min(1, Double(sessionsThisWeek) / Double(weeklyTargetDays)) : 0
    }

    /// Whether a session has already been recorded today.
    var practicedToday: Bool {
        guard let last = lastSessionDate else { return false }
        return Calendar.current.isDate(last, inSameDayAs: Date())
    }

    /// Days since the last session (nil if the user has never practiced).
    var daysSinceLastSession: Int? {
        guard let last = lastSessionDate else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: last),
                                  to: cal.startOfDay(for: Date())).day
    }

    // MARK: - Level / XP

    /// Current level derived from total XP. Each level needs progressively more XP.
    var level: Int { max(1, Int((Double(totalXP) / 100.0).squareRoot()) + 1) }

    private func xpFloor(forLevel level: Int) -> Int {
        let n = max(0, level - 1)
        return n * n * 100
    }

    /// XP accumulated within the current level.
    var xpIntoLevel: Int { totalXP - xpFloor(forLevel: level) }

    /// XP span between the current level and the next one.
    var xpForNextLevel: Int { xpFloor(forLevel: level + 1) - xpFloor(forLevel: level) }

    /// 0...1 progress towards the next level.
    var levelProgress: Double {
        xpForNextLevel > 0 ? min(1, Double(xpIntoLevel) / Double(xpForNextLevel)) : 0
    }

    /// Minutes practiced per weekday for the last 7 days (oldest first).
    var weeklyActivity: [(label: String, minutes: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let fmt = DateFormatter()
        fmt.locale = .current
        fmt.dateFormat = "EEE"
        return (0..<7).reversed().compactMap { offset -> (label: String, minutes: Int)? in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let minutes = sessions
                .filter { cal.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 + $1.durationMinutes }
            return (fmt.string(from: day), minutes)
        }
    }

    // MARK: - Mutations

    func completeOnboarding(levelKey: String? = nil,
                                   goalKey: String? = nil,
                                   focusAreas: [String]? = nil,
                                   weeklyTarget: Int? = nil,
                                   preferredTime: String? = nil,
                                   sessionLength: Int? = nil) {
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
        // first_step unlocks on the first real practice session, not onboarding alone.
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

    /// Persists quest completion after a real GuidedSession finish (no XP by itself).
    func markQuestCompleted(_ keyPrefix: String) {
        guard !completedQuestKeys.contains(keyPrefix) else { return }
        completedQuestKeys.append(keyPrefix)
        persist()
    }

    /// Records a completed practice session and updates streak + totals.
    func completeSession(minutes: Int, poseKey: String? = nil, accuracy: Double? = nil) {
        let awarded = max(0, minutes)
        guard awarded > 0 else { return }
        completedMinutes += awarded
        let record = SessionRecord(durationMinutes: awarded, poseKey: poseKey, accuracy: accuracy)
        sessions.append(record)
        if let modelContext {
            modelContext.insert(
                SessionRecordModel(
                    recordId: record.id,
                    date: record.date,
                    durationMinutes: awarded,
                    poseKey: poseKey,
                    accuracy: accuracy
                )
            )
        }

        // Award XP: time practiced plus an accuracy bonus from the AI coach.
        let previousStage = SanctuaryStage.stage(forXP: totalXP)
        let accuracyBonus = Int((accuracy ?? 0) * 20)
        totalXP += awarded * 10 + accuracyBonus
        syncSanctuaryXP()
        lastSessionScore = accuracy != nil ? Int((accuracy ?? 0) * 100) : 0

        updateStreak()
        pulseAnimation.toggle()
        notifySessionRewards(previousStage: previousStage)

        AnalyticsManager.shared.log(event: "session_complete",
                                    parameters: ["minutes": awarded,
                                                 "pose": poseKey ?? "free",
                                                 "accuracy": Int((accuracy ?? 0) * 100)])
        FirebaseManager.shared.saveUserStats(userId: currentUserId,
                                             name: displayName,
                                             minutes: completedMinutes,
                                             streak: streakDays,
                                             xp: totalXP,
                                             level: level)
        if defaults === UserDefaults.standard {
            let end = record.date
            let sessionId = record.id
            Task {
                await HealthKitManager.shared.recordCompletedPractice(
                    minutes: awarded,
                    poseKey: poseKey,
                    sessionId: sessionId,
                    endDate: end
                )
            }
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
                // already counted today — no change
            } else if let yesterday = cal.date(byAdding: .day, value: -1, to: today),
                      cal.isDate(lastDay, inSameDayAs: yesterday) {
                streakDays += 1
            } else {
                streakDays = 1   // streak broken
            }
        } else {
            streakDays = 1
        }
        lastSessionDate = today
    }
    
    func updateProfile(name: String, avatarData: Data?, avatarPresetIndex: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.displayName = trimmed.isEmpty ? "Yogi" : trimmed
        self.avatarData = avatarData
        self.avatarPresetIndex = avatarPresetIndex
        avatarStorage.save(avatarData)
        persist()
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
        guard defaults === UserDefaults.standard else { return }
        NotificationManager.shared.refreshSchedules(
            sessions: sessions,
            streakDays: streakDays,
            practicedToday: practicedToday,
            preferredTimeKey: preferredTimeKey
        )
    }

    func reset() {
        hasCompletedOnboarding = false
        earnedAchievements = []
        completedMinutes = 0
        streakDays = 0
        lastSessionDate = nil
        moodKey = "mood.calm"
        journalEntries = []
        sessions = []
        totalXP = 0
        lastSessionScore = 0
        onboardingLevelKey = "onb.level.beginner"
        onboardingGoalKey = "onb.goal.flexibility"
        completedQuestKeys = []
        focusAreaKeys = []
        weeklyTargetDays = 3
        preferredTimeKey = "onb.time.morning"
        sessionLengthMinutes = 10
        selectedTab = 0
        pendingDeepLink = nil
        displayName = "Yogi"
        avatarData = nil
        avatarPresetIndex = 0
        avatarStorage.delete()
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: "hasCompletedOnboarding")
        defaults.removeObject(forKey: "yoga_journal_weekly_reflection_v1")
        defaults.removeObject(forKey: AIProxyService.consentDefaultsKey)
        if let modelContext {
            clearSwiftDataRecords(in: modelContext)
        }
        defaults.removeObject(forKey: LegacyStateMigrator.migratedFlagKey)
        if defaults === UserDefaults.standard {
            WidgetDataStore.clear()
            HealthKitManager.shared.resetSyncedState()
        }
    }

    // MARK: - Persistence

    private struct Snapshot: Codable {
        var hasCompletedOnboarding: Bool
        var earnedAchievements: [String]
        var completedMinutes: Int
        var streakDays: Int
        var lastSessionDate: Date?
        var moodKey: String
        var journalEntries: [JournalEntry]
        var sessions: [SessionRecord]
        var totalXP: Int
        var lastSessionScore: Int
        var onboardingLevelKey: String
        var onboardingGoalKey: String
        var focusAreaKeys: [String]?
        var weeklyTargetDays: Int?
        var preferredTimeKey: String?
        var sessionLengthMinutes: Int?
        var displayName: String?
        var avatarData: Data?
        var avatarPresetIndex: Int?
        var completedQuestKeys: [String]?
    }

    private func persist() {
        let snapshot = Snapshot(
            hasCompletedOnboarding: hasCompletedOnboarding,
            earnedAchievements: earnedAchievements,
            completedMinutes: completedMinutes,
            streakDays: streakDays,
            lastSessionDate: lastSessionDate,
            moodKey: moodKey,
            journalEntries: journalEntries,
            sessions: sessions,
            totalXP: totalXP,
            lastSessionScore: lastSessionScore,
            onboardingLevelKey: onboardingLevelKey,
            onboardingGoalKey: onboardingGoalKey,
            focusAreaKeys: focusAreaKeys,
            weeklyTargetDays: weeklyTargetDays,
            preferredTimeKey: preferredTimeKey,
            sessionLengthMinutes: sessionLengthMinutes,
            displayName: displayName,
            avatarData: nil,
            avatarPresetIndex: avatarPresetIndex,
            completedQuestKeys: completedQuestKeys
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: storageKey)
        }
        syncWidgetSnapshot()
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            // Migrate the legacy onboarding flag if present.
            hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
            avatarData = avatarStorage.load()
            syncWidgetSnapshot()
            return
        }
        hasCompletedOnboarding = snapshot.hasCompletedOnboarding
        earnedAchievements = snapshot.earnedAchievements
        completedMinutes = snapshot.completedMinutes
        streakDays = snapshot.streakDays
        lastSessionDate = snapshot.lastSessionDate
        moodKey = snapshot.moodKey
        journalEntries = snapshot.journalEntries
        sessions = snapshot.sessions
        totalXP = snapshot.totalXP
        lastSessionScore = snapshot.lastSessionScore
        onboardingLevelKey = snapshot.onboardingLevelKey
        onboardingGoalKey = snapshot.onboardingGoalKey
        focusAreaKeys = snapshot.focusAreaKeys ?? []
        weeklyTargetDays = snapshot.weeklyTargetDays ?? 3
        preferredTimeKey = snapshot.preferredTimeKey ?? "onb.time.morning"
        sessionLengthMinutes = snapshot.sessionLengthMinutes ?? 10
        let loadedName = snapshot.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        displayName = loadedName.isEmpty ? "Yogi" : loadedName
        avatarPresetIndex = snapshot.avatarPresetIndex ?? 0
        completedQuestKeys = snapshot.completedQuestKeys ?? []

        if let diskAvatar = avatarStorage.load() {
            avatarData = diskAvatar
        } else if let legacyAvatar = snapshot.avatarData {
            avatarData = legacyAvatar
            if avatarStorage.save(legacyAvatar) {
                persist()
            }
        }
        syncWidgetSnapshot()
    }
}

// MARK: - Deep Links & Widget Snapshot

extension AppState {
    func handleDeepLink(_ link: YogaDeepLink) {
        guard link != .activePractice else { return }
        pendingDeepLink = link
        guard hasCompletedOnboarding else { return }
        routeTab(for: link)
    }

    private func routeTab(for link: YogaDeepLink) {
        switch link {
        case .startToday, .sanctuary, .builder:
            selectedTab = 0
        case .breathing:
            selectedTab = 2
        case .activePractice:
            break
        }
    }

    func buildWidgetSnapshot() -> WidgetSanctuarySnapshot {
        let stage = SanctuaryStage.stage(forXP: totalXP)
        let xpToNext = stage.nextStage.map { max(0, $0.minimumXP - totalXP) } ?? 0
        let plan = AdaptivePlanEngine.plan(for: self)
        return WidgetSanctuarySnapshot(
            streakDays: streakDays,
            sessionsThisWeek: sessionsThisWeek,
            weeklyTargetDays: weeklyTargetDays,
            sanctuaryStageRawValue: stage.rawValue,
            sanctuaryStageTitle: stage.title,
            totalXP: totalXP,
            xpToNextStage: xpToNext,
            practicedToday: practicedToday,
            suggestedPracticeTitle: plan.title,
            suggestedMinutes: plan.totalMinutes,
            updatedAt: Date()
        )
    }

    func syncWidgetSnapshot() {
        guard defaults === UserDefaults.standard else { return }
        WidgetDataStore.save(buildWidgetSnapshot())
    }
}

// MARK: - SwiftData Sync

extension AppState {
    func attachModelContext(_ context: ModelContext, defaults: UserDefaults? = nil) {
        self.modelContext = context
        LegacyStateMigrator.migrateIfNeeded(app: self, context: context, defaults: defaults ?? self.defaults)
    }

    private func notifySessionRewards(previousStage: SanctuaryStage) {
        let stageEvolved = SanctuaryStage.stage(forXP: totalXP).rawValue > previousStage.rawValue
        if stageEvolved {
            YogaAudioEngine.shared.playSFX(.stageUp)
            HapticsManager.shared.playStageEvolution()
        }
        let newlyUnlocked = AchievementDefinition.newlyUnlockedKeys(for: self)
        for key in newlyUnlocked {
            unlockAchievement(key, persistAndNotify: false)
        }
        if !newlyUnlocked.isEmpty {
            YogaAudioEngine.shared.playSFX(.trophyUnlock)
            if !stageEvolved {
                HapticsManager.shared.playSuccess()
            }
        }
    }

    private func syncSanctuaryXP() {
        guard let modelContext else { return }
        do {
            let states = try modelContext.fetch(FetchDescriptor<SanctuaryStateModel>())
            let targetStage = LegacyStateMigrator.sanctuaryStage(forXP: totalXP)
            if let state = states.first {
                state.gardenXP = totalXP
                state.stage = max(state.stage, targetStage)
            } else {
                modelContext.insert(SanctuaryStateModel(stage: targetStage, gardenXP: totalXP))
            }
            saveModelContext(modelContext)
        } catch {
            #if DEBUG
            print("SwiftData syncSanctuaryXP fetch failed: \(error.localizedDescription)")
            #endif
        }
    }

    private func clearSwiftDataRecords(in context: ModelContext) {
        do {
            try context.fetch(FetchDescriptor<SessionRecordModel>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<JournalEntryModel>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<CustomFlowModel>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<SanctuaryStateModel>()).forEach(context.delete)
            let days = try context.fetch(FetchDescriptor<CourseDay>())
            for day in days {
                day.isCompleted = false
            }
            saveModelContext(context)
        } catch {
            #if DEBUG
            print("SwiftData clearSwiftDataRecords fetch failed: \(error.localizedDescription)")
            #endif
        }
    }

    private func saveModelContext(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("SwiftData save failed: \(error.localizedDescription)")
            #endif
        }
    }
}
