import Foundation
import HealthKit
import Observation

nonisolated enum HealthKitPracticeKind: Equatable, Sendable {
    case yogaWorkout
    case mindfulSession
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

    private let healthStore = HKHealthStore()

    /// True only when at least one write type is `.sharingAuthorized`.
    var isAuthorized: Bool = false

    /// Controls automatic HealthKit writes when completing sessions.
    var autoSyncEnabled: Bool {
        didSet {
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

    private var typesToRead: Set<HKObjectType> {
        [mindfulType, workoutType]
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

    /// Re-reads write authorization from HealthKit. Never invents a granted state.
    func refreshAuthorizationStatus() {
        guard isAvailable else {
            applyAuthorized(false)
            return
        }
        applyAuthorized(computeIsAuthorized())
    }

    func requestAuthorization() async {
        guard isAvailable else {
            applyAuthorized(false)
            return
        }

        // FoodTracker pattern: don't over-request; respect prior denial.
        if writeStatuses().contains(.notDetermined) {
            do {
                try await healthStore.requestAuthorization(toShare: typesToWrite, read: typesToRead)
            } catch {
                #if DEBUG
                print("HealthKit authorization failed: \(error.localizedDescription)")
                #endif
            }
        }

        // requestAuthorization "success" ≠ user granted — always re-check.
        let authorized = computeIsAuthorized()
        await MainActor.run {
            self.isAuthorized = authorized
        }
    }

    /// Routes a completed practice to either a `.yoga` workout with active calories or a `.mindfulSession`.
    func recordCompletedPractice(
        minutes: Int,
        poseKey: String?,
        endDate: Date = Date(),
        respectAutoSync: Bool = true
    ) async {
        guard minutes > 0, isAvailable else { return }
        refreshAuthorizationStatus()
        guard isAuthorized else { return }
        if respectAutoSync && !autoSyncEnabled { return }

        let start = endDate.addingTimeInterval(TimeInterval(-minutes * 60))
        let kind = Self.classifyPractice(poseKey: poseKey)
        switch kind {
        case .yogaWorkout:
            let calories = Self.estimatedCalories(minutes: minutes, kind: .yogaWorkout)
            await saveYogaWorkout(
                durationMinutes: minutes,
                calories: calories,
                startDate: start,
                endDate: endDate
            )
        case .mindfulSession:
            await saveMindfulMinutes(minutes: minutes, startDate: start, endDate: endDate)
        }
    }

    /// Honest sync UX (WorkoutTracker `syncWeightFromHealthKit` style):
    /// refresh/re-prompt if needed, then optionally replay the latest session write.
    func syncNow(replayMinutes: Int? = nil, poseKey: String? = nil, endDate: Date? = nil) async {
        await requestAuthorization()

        guard isAuthorized,
              let minutes = replayMinutes,
              minutes > 0
        else { return }

        await recordCompletedPractice(
            minutes: minutes,
            poseKey: poseKey,
            endDate: endDate ?? Date(),
            respectAutoSync: false
        )
    }

    func saveMindfulMinutes(minutes: Int, startDate: Date, endDate: Date) async {
        refreshAuthorizationStatus()
        guard isAuthorized else { return }
        guard healthStore.authorizationStatus(for: mindfulType) == .sharingAuthorized else { return }

        let sample = HKCategorySample(type: mindfulType, value: 0, start: startDate, end: endDate)

        do {
            try await healthStore.save(sample)
            #if DEBUG
            print("Successfully saved \(minutes) mindful minutes.")
            #endif
        } catch {
            #if DEBUG
            print("Error saving mindful minutes: \(error.localizedDescription)")
            #endif
            refreshAuthorizationStatus()
        }
    }

    func saveYogaWorkout(durationMinutes: Int, calories: Double, startDate: Date, endDate: Date) async {
        refreshAuthorizationStatus()
        guard isAuthorized else { return }
        guard healthStore.authorizationStatus(for: workoutType) == .sharingAuthorized else { return }

        let config = HKWorkoutConfiguration()
        config.activityType = .yoga
        config.locationType = .indoor

        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: startDate)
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
        } catch {
            #if DEBUG
            print("Error saving yoga workout: \(error.localizedDescription)")
            #endif
            refreshAuthorizationStatus()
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
        writeStatuses().contains(.sharingAuthorized)
    }

    private func applyAuthorized(_ value: Bool) {
        if Thread.isMainThread {
            isAuthorized = value
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.isAuthorized = value
            }
        }
    }
}
