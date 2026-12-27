import Foundation
import HealthKit
import Observation

nonisolated enum HealthKitPracticeKind: Equatable, Sendable {
    case yogaWorkout
    case mindfulSession
}

nonisolated struct HealthKitBatchSyncReport: Equatable, Sendable {
    let newlySynced: Int
    let alreadySynced: Int
    let failed: Int
}

nonisolated struct HealthReadinessSnapshot: Equatable, Sendable {
    let sleepHours: Double?
    let hrvMilliseconds: Double?
    let recommendedIntensity: PracticeIntensity
    let headline: String
    let fetchedAt: Date

    var formattedMetrics: String {
        var parts: [String] = []
        if let sleepHours {
            let totalMins = Int((sleepHours * 60).rounded())
            parts.append(L("health.readiness.sleep_hm", totalMins / 60, totalMins % 60))
        }
        if let hrvMilliseconds {
            parts.append(L("health.readiness.hrv_ms", Int(hrvMilliseconds.rounded())))
        }
        return parts.joined(separator: " · ")
    }
}

/// HealthKit auth + writes. Patterns aligned with FoodTracker:
/// - prompt only when status is `.notDetermined`
/// - always re-read `authorizationStatus(for:)` after request (never invent granted)
/// - update `isAuthorized` on the MainActor
@MainActor
@Observable
final class HealthKitManager {
    static let shared = HealthKitManager()
    nonisolated static let autoSyncDefaultsKey = "yoga_healthkit_auto_sync_v1"
    nonisolated static let syncedSessionIdsDefaultsKey = "yoga_healthkit_synced_ids_v1"
    private nonisolated static let maxTrackedSyncedIds = 500

    private let healthStore = HKHealthStore()

    /// True only when workout or mindful session write access is `.sharingAuthorized`.
    var isAuthorized: Bool = false
    /// True when all HealthKit write types have been explicitly denied by the user.
    var isAllDenied: Bool = false
    /// Latest Apple Health Sleep & HRV recovery readiness snapshot for adapting Today's practice.
    var readinessSnapshot: HealthReadinessSnapshot?

    private var isResettingState = false

    /// Controls automatic HealthKit writes when completing sessions.
    var autoSyncEnabled: Bool {
        didSet {
            guard !isResettingState else { return }
            UserDefaults.standard.set(autoSyncEnabled, forKey: Self.autoSyncDefaultsKey)
        }
    }

    var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    private var mindfulType: HKCategoryType {
        HKCategoryType(.mindfulSession)
    }

    private var workoutType: HKSampleType {
        HKObjectType.workoutType()
    }

    private var activeEnergyType: HKQuantityType {
        HKQuantityType(.activeEnergyBurned)
    }

    private var typesToWrite: Set<HKSampleType> {
        [mindfulType, workoutType, activeEnergyType]
    }

    private var sleepType: HKCategoryType {
        HKCategoryType(.sleepAnalysis)
    }

    private var hrvType: HKQuantityType {
        HKQuantityType(.heartRateVariabilitySDNN)
    }

    private var typesToRead: Set<HKObjectType> {
        [sleepType, hrvType]
    }

    init() {
        if UserDefaults.standard.object(forKey: Self.autoSyncDefaultsKey) != nil {
            self.autoSyncEnabled = UserDefaults.standard.bool(forKey: Self.autoSyncDefaultsKey)
        } else {
            self.autoSyncEnabled = true
        }
        refreshAuthorizationStatus()
    }

    nonisolated deinit {}

    nonisolated static func classifyPractice(poseKey: String?) -> HealthKitPracticeKind {
        let normalized = poseKey?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if normalized.isEmpty
            || normalized.hasPrefix("breath.")
            || normalized.hasPrefix("meditation.")
            || normalized.hasPrefix("ambient")
            || normalized.hasPrefix("mindful") {
            return .mindfulSession
        }
        return .yogaWorkout
    }

    nonisolated static func estimatedCalories(minutes: Int, kind: HealthKitPracticeKind) -> Double {
        guard minutes > 0 else { return 0 }
        switch kind {
        case .yogaWorkout:
            return Double(minutes) * 3.5
        case .mindfulSession:
            return 0
        }
    }

    nonisolated static func isSessionSynced(_ sessionId: UUID, defaults: UserDefaults = .standard) -> Bool {
        let ids = defaults.stringArray(forKey: syncedSessionIdsDefaultsKey) ?? []
        return ids.contains(sessionId.uuidString)
    }

    nonisolated static func recordSyncedSessionId(_ sessionId: UUID, defaults: UserDefaults = .standard) {
        var ids = defaults.stringArray(forKey: syncedSessionIdsDefaultsKey) ?? []
        let target = sessionId.uuidString
        ids.removeAll { $0 == target }
        ids.append(target)
        if ids.count > maxTrackedSyncedIds {
            ids = Array(ids.suffix(maxTrackedSyncedIds))
        }
        defaults.set(ids, forKey: syncedSessionIdsDefaultsKey)
    }

    func resetSyncedState() {
        isResettingState = true
        autoSyncEnabled = true
        isResettingState = false
        UserDefaults.standard.removeObject(forKey: Self.autoSyncDefaultsKey)
        UserDefaults.standard.removeObject(forKey: Self.syncedSessionIdsDefaultsKey)
    }

    /// Re-reads write authorization from HealthKit. Never invents a granted state.
    func refreshAuthorizationStatus() {
        guard isAvailable else {
            isAuthorized = false
            isAllDenied = false
            return
        }
        isAuthorized = computeIsAuthorized()
        let statuses = writeStatuses()
        isAllDenied = !isAuthorized && !statuses.contains(.notDetermined)
    }

    func requestAuthorization() async {
        guard isAvailable else {
            isAuthorized = false
            isAllDenied = false
            return
        }

        let authRequestStatus = try? await healthStore.statusForAuthorizationRequest(
            toShare: typesToWrite,
            read: typesToRead
        )
        if authRequestStatus == .shouldRequest || writeStatuses().contains(.notDetermined) {
            do {
                try await healthStore.requestAuthorization(toShare: typesToWrite, read: typesToRead)
            } catch {
                #if DEBUG
                print("HealthKit authorization failed: \(error.localizedDescription)")
                #endif
            }
        }

        // requestAuthorization "success" ≠ user granted — always re-check.
        refreshAuthorizationStatus()
        if isAuthorized {
            await refreshReadiness()
        }
    }

    /// Evaluates sleep duration and HRV into an adaptive Yoga practice readiness recommendation.
    nonisolated static func evaluateReadiness(
        sleepHours: Double?,
        hrvMilliseconds: Double?,
        now: Date = Date()
    ) -> HealthReadinessSnapshot? {
        guard sleepHours != nil || hrvMilliseconds != nil else { return nil }

        let lowSleep = (sleepHours ?? 7.5) < 6.5
        let lowHRV = (hrvMilliseconds ?? 50.0) < 35.0
        let highSleep = (sleepHours ?? 0.0) >= 7.5
        let strongHRV = hrvMilliseconds.map { $0 >= 55.0 } ?? true

        if lowSleep || lowHRV {
            return HealthReadinessSnapshot(
                sleepHours: sleepHours,
                hrvMilliseconds: hrvMilliseconds,
                recommendedIntensity: .restore,
                headline: L("health.readiness.restore"),
                fetchedAt: now
            )
        } else if highSleep && strongHRV {
            return HealthReadinessSnapshot(
                sleepHours: sleepHours,
                hrvMilliseconds: hrvMilliseconds,
                recommendedIntensity: .energize,
                headline: L("health.readiness.energize"),
                fetchedAt: now
            )
        } else {
            return HealthReadinessSnapshot(
                sleepHours: sleepHours,
                hrvMilliseconds: hrvMilliseconds,
                recommendedIntensity: .balanced,
                headline: L("health.readiness.balanced"),
                fetchedAt: now
            )
        }
    }

    /// Fetches last 24h Sleep & HRV from Apple Health when available and updates `readinessSnapshot`.
    func refreshReadiness() async {
        guard isAvailable, isAuthorized else { return }
        let now = Date()
        let lookback = now.addingTimeInterval(-24 * 3600)

        async let sleep = fetchSleepHours(start: lookback, end: now)
        async let hrv = fetchLatestHRV(start: lookback, end: now)
        let (sleepHours, hrvMs) = await (sleep, hrv)
        readinessSnapshot = Self.evaluateReadiness(sleepHours: sleepHours, hrvMilliseconds: hrvMs, now: now)
    }

    private func fetchSleepHours(start: Date, end: Date) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: sleepType, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 64
        )
        guard let samples = try? await descriptor.result(for: healthStore), !samples.isEmpty else {
            return nil
        }
        let asleepValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]
        let totalSeconds = samples
            .filter { asleepValues.contains($0.value) }
            .reduce(0.0) { $0 + max(0, $1.endDate.timeIntervalSince($1.startDate)) }
        guard totalSeconds > 600 else { return nil }
        return totalSeconds / 3600.0
    }

    private func fetchLatestHRV(start: Date, end: Date) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: hrvType, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        guard let sample = try? await descriptor.result(for: healthStore).first else {
            return nil
        }
        return sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
    }

    /// Routes a completed practice to either a `.yoga` workout with active calories or a `.mindfulSession`.
    @discardableResult
    func recordCompletedPractice(
        minutes: Int,
        poseKey: String?,
        sessionId: UUID? = nil,
        endDate: Date = Date(),
        respectAutoSync: Bool = true
    ) async -> Bool {
        guard minutes > 0, isAvailable else { return false }
        refreshAuthorizationStatus()
        guard isAuthorized else { return false }
        if respectAutoSync && !autoSyncEnabled { return false }
        if let sessionId, Self.isSessionSynced(sessionId) { return true }

        let start = endDate.addingTimeInterval(TimeInterval(-minutes * 60))
        let kind = Self.classifyPractice(poseKey: poseKey)
        let saved: Bool
        switch kind {
        case .yogaWorkout:
            let calories = Self.estimatedCalories(minutes: minutes, kind: .yogaWorkout)
            saved = await saveYogaWorkout(
                durationMinutes: minutes,
                calories: calories,
                sessionId: sessionId,
                startDate: start,
                endDate: endDate
            )
        case .mindfulSession:
            saved = await saveMindfulMinutes(
                minutes: minutes,
                sessionId: sessionId,
                startDate: start,
                endDate: endDate
            )
        }

        if saved, let sessionId {
            Self.recordSyncedSessionId(sessionId)
        }
        return saved
    }

    /// Honest sync UX (WorkoutTracker `syncWeightFromHealthKit` style):
    /// refresh/re-prompt if needed, then optionally replay the latest session write.
    @discardableResult
    func syncNow(
        replayMinutes: Int? = nil,
        poseKey: String? = nil,
        sessionId: UUID? = nil,
        endDate: Date? = nil
    ) async -> Bool {
        await requestAuthorization()

        guard isAuthorized else { return false }
        guard let minutes = replayMinutes, minutes > 0 else { return true }

        return await recordCompletedPractice(
            minutes: minutes,
            poseKey: poseKey,
            sessionId: sessionId,
            endDate: endDate ?? Date(),
            respectAutoSync: false
        )
    }

    /// Authorizes once, then replays unsynced sessions while distinguishing already-synced items from failures.
    func syncSessions(_ sessions: [SessionRecord]) async -> HealthKitBatchSyncReport {
        await requestAuthorization()
        guard isAuthorized else {
            return HealthKitBatchSyncReport(newlySynced: 0, alreadySynced: 0, failed: sessions.count)
        }

        var newlySynced = 0
        var alreadySynced = 0
        var failed = 0
        for session in sessions {
            guard session.durationMinutes > 0 else { continue }
            if Self.isSessionSynced(session.id) {
                alreadySynced += 1
                continue
            }
            let saved = await recordCompletedPractice(
                minutes: session.durationMinutes,
                poseKey: session.poseKey,
                sessionId: session.id,
                endDate: session.date,
                respectAutoSync: false
            )
            if saved {
                newlySynced += 1
            } else {
                failed += 1
            }
        }
        return HealthKitBatchSyncReport(
            newlySynced: newlySynced,
            alreadySynced: alreadySynced,
            failed: failed
        )
    }

    @discardableResult
    func saveMindfulMinutes(
        minutes: Int,
        sessionId: UUID? = nil,
        startDate: Date,
        endDate: Date
    ) async -> Bool {
        refreshAuthorizationStatus()
        guard isAuthorized else { return false }
        guard healthStore.authorizationStatus(for: mindfulType) == .sharingAuthorized else { return false }

        let metadata: [String: Any]? = sessionId.map { [HKMetadataKeyExternalUUID: $0.uuidString] }
        let sample = HKCategorySample(
            type: mindfulType,
            value: HKCategoryValue.notApplicable.rawValue,
            start: startDate,
            end: endDate,
            metadata: metadata
        )

        do {
            try await healthStore.save(sample)
            #if DEBUG
            print("Successfully saved \(minutes) mindful minutes.")
            #endif
            return true
        } catch {
            #if DEBUG
            print("Error saving mindful minutes: \(error.localizedDescription)")
            #endif
            refreshAuthorizationStatus()
            return false
        }
    }

    @discardableResult
    func saveYogaWorkout(
        durationMinutes: Int,
        calories: Double,
        sessionId: UUID? = nil,
        startDate: Date,
        endDate: Date
    ) async -> Bool {
        refreshAuthorizationStatus()
        guard isAuthorized else { return false }
        guard healthStore.authorizationStatus(for: workoutType) == .sharingAuthorized else { return false }

        let config = HKWorkoutConfiguration()
        config.activityType = .yoga
        config.locationType = .indoor

        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: startDate)
            if let sessionId {
                try await builder.addMetadata([HKMetadataKeyExternalUUID: sessionId.uuidString])
            }
            if calories > 0, healthStore.authorizationStatus(for: activeEnergyType) == .sharingAuthorized {
                let energy = HKQuantity(unit: .kilocalorie(), doubleValue: calories)
                let sample = HKCumulativeQuantitySample(
                    type: activeEnergyType,
                    quantity: energy,
                    start: startDate,
                    end: endDate
                )
                try await builder.addSamples([sample])
            }
            try await builder.endCollection(at: endDate)
            _ = try await builder.finishWorkout()
            #if DEBUG
            print("Successfully saved yoga workout (\(durationMinutes) min).")
            #endif
            return true
        } catch {
            builder.discardWorkout()
            #if DEBUG
            print("Error saving yoga workout: \(error.localizedDescription)")
            #endif
            refreshAuthorizationStatus()
            return false
        }
    }

    private func writeStatuses() -> [HKAuthorizationStatus] {
        [
            healthStore.authorizationStatus(for: workoutType),
            healthStore.authorizationStatus(for: mindfulType),
            healthStore.authorizationStatus(for: activeEnergyType)
        ]
    }

    private func computeIsAuthorized() -> Bool {
        healthStore.authorizationStatus(for: workoutType) == .sharingAuthorized
            || healthStore.authorizationStatus(for: mindfulType) == .sharingAuthorized
    }
}
