import UIKit
internal import SwiftUI
import Foundation
import SwiftData

// MARK: - Persistence, Reset, Deep Links & SwiftData Sync

extension AppState {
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
        activePose = nil
        pendingDeepLink = nil
        displayName = L("Yogi")
        avatarData = nil
        avatarPresetIndex = 0
        avatarWriteTask?.cancel()
        avatarWriteTask = nil
        avatarStorage.delete()
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: "hasCompletedOnboarding")
        defaults.removeObject(forKey: "yoga_journal_weekly_reflection_v1")
        defaults.removeObject(forKey: AIProxyService.consentDefaultsKey)
        defaults.removeObject(forKey: CameraManager.handsFreeDefaultsKey)
        defaults.removeObject(forKey: "yoga.theme.appearanceMode")
        defaults.removeObject(forKey: YogaAudioEngine.storageKey)
        defaults.removeObject(forKey: YogaSpotlightTourManager.storageKey)
        defaults.removeObject(forKey: "yoga_hidden_leaderboard_users_v1")
        defaults.removeObject(forKey: Self.pendingLocalWipeKey)
        if let modelContext {
            clearSwiftDataRecords(in: modelContext)
        }
        defaults.removeObject(forKey: LegacyStateMigrator.migratedFlagKey)
        if defaults === UserDefaults.standard {
            WidgetDataStore.clear()
            HealthKitManager.shared.resetSyncedState()
            LiveActivityManager.shared.endAllIfNeeded()
            AIProxyService.shared.hasCloudAIConsent = false
            AnalyticsManager.shared.resetAnalyticsData()
            YogaSpotlightTourManager.shared.reset()
            ThemeManager.shared.resetToDefault()
            YogaAudioEngine.shared.resetToDefaults()
            AppReviewManager.shared.reset()
            AppLanguageManager.shared.resetToSystem()
        }
    }

    func persist() {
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

    func load() {
        guard let data = defaults.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
            loadAvatarOnStartup(legacyAvatar: nil)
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
        let loadedName = String((snapshot.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").prefix(32))
        displayName = loadedName.isEmpty ? L("Yogi") : loadedName
        avatarPresetIndex = snapshot.avatarPresetIndex ?? 0
        completedQuestKeys = snapshot.completedQuestKeys ?? []

        loadAvatarOnStartup(legacyAvatar: snapshot.avatarData)
        normalizeStreakIfExpired()
        syncWidgetSnapshot()
    }

    private func loadAvatarOnStartup(legacyAvatar: Data?) {
        if defaults !== UserDefaults.standard {
            if let diskAvatar = avatarStorage.load() {
                avatarData = diskAvatar
            } else if let legacyAvatar {
                let sanitized = AvatarStorage.downsampleToJPEG(legacyAvatar) ?? legacyAvatar
                avatarData = sanitized
                if avatarStorage.save(sanitized) {
                    persist()
                }
            }
            return
        }

        let storage = avatarStorage
        Task { @MainActor [weak self] in
            let loaded = await storage.loadAsync()
            if let loaded {
                self?.setDecodedAvatarIfUnchanged(data: loaded.data, image: loaded.image)
            } else if let legacyAvatar {
                let sanitized = await Task.detached(priority: .utility) {
                    guard let jpeg = AvatarStorage.downsampleToJPEG(legacyAvatar) else { return nil as (Data, UIImage?)? }
                    _ = storage.save(jpeg)
                    return (jpeg, UIImage(data: jpeg))
                }.value
                if let sanitized {
                    self?.setDecodedAvatarIfUnchanged(data: sanitized.0, image: sanitized.1)
                    self?.persist()
                }
            }
        }
    }

    // MARK: - Deep Links & Widget Snapshot

    func handleDeepLink(_ link: YogaDeepLink) {
        guard link != .activePractice else { return }
        pendingDeepLink = link
        guard hasCompletedOnboarding else { return }
        routeTab(for: link)
    }

    func routeTab(for link: YogaDeepLink) {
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
            updatedAt: Date(),
            lastSessionDate: lastSessionDate
        )
    }

    func syncWidgetSnapshot() {
        guard defaults === UserDefaults.standard else { return }
        WidgetDataStore.save(buildWidgetSnapshot())
    }

    // MARK: - SwiftData Sync

    func attachModelContext(
        _ context: ModelContext,
        defaults: UserDefaults? = nil,
        isInMemory: Bool = false
    ) {
        self.modelContext = context
        LegacyStateMigrator.migrateIfNeeded(
            app: self,
            context: context,
            defaults: defaults ?? self.defaults,
            persistCompletionFlag: !isInMemory
        )
    }

    func notifySessionRewards(previousStage: SanctuaryStage) {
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

    func syncSanctuaryXP() {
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

    func clearSwiftDataRecords(in context: ModelContext) {
        do {
            try context.fetch(FetchDescriptor<SessionRecordModel>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<JournalEntryModel>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<CustomFlowModel>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<SanctuaryStateModel>()).forEach(context.delete)
            let courses = try context.fetch(FetchDescriptor<YogaCourse>())
            for course in courses where course.title.hasPrefix("course.adaptive.title.") {
                context.delete(course)
            }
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

    func saveModelContext(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("SwiftData save failed: \(error.localizedDescription)")
            #endif
        }
    }
}
