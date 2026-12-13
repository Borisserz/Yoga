import Foundation
import HealthKit
import Observation

/// HealthKit auth + writes. Patterns aligned with FoodTracker:
/// - prompt only when status is `.notDetermined`
/// - always re-read `authorizationStatus(for:)` after request (never invent granted)
/// - update `isAuthorized` on the MainActor
@Observable
final class HealthKitManager {
    static let shared = HealthKitManager()
    private let healthStore = HKHealthStore()

    /// True only when at least one write type is `.sharingAuthorized`.
    var isAuthorized: Bool = false

    private var mindfulType: HKCategoryType {
        HKObjectType.categoryType(forIdentifier: .mindfulSession)!
    }

    private var workoutType: HKSampleType {
        HKObjectType.workoutType()
    }

    private var activeEnergyType: HKQuantityType {
        HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
    }

    private var typesToWrite: Set<HKSampleType> {
        [mindfulType, workoutType, activeEnergyType]
    }

    private var typesToRead: Set<HKObjectType> {
        [mindfulType, workoutType]
    }

    init() {
        refreshAuthorizationStatus()
    }

    /// Re-reads write authorization from HealthKit. Never invents a granted state.
    func refreshAuthorizationStatus() {
        guard HKHealthStore.isHealthDataAvailable() else {
            applyAuthorized(false)
            return
        }
        applyAuthorized(computeIsAuthorized())
    }

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else {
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

    /// Honest sync UX (WorkoutTracker `syncWeightFromHealthKit` style):
    /// refresh/re-prompt if needed, then optionally replay the latest session write.
    func syncNow(replayMinutes: Int? = nil, endDate: Date? = nil) async {
        await requestAuthorization()

        guard isAuthorized,
              let minutes = replayMinutes, minutes > 0,
              let endDate
        else { return }

        let start = endDate.addingTimeInterval(TimeInterval(-minutes * 60))
        await saveMindfulMinutes(minutes: minutes, startDate: start, endDate: endDate)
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
