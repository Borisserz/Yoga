import Foundation
import Observation
#if canImport(ActivityKit)
import ActivityKit
#endif

@MainActor
@Observable
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    #if canImport(ActivityKit)
    private var currentActivity: Activity<PracticeActivityAttributes>?
    private var lastPushDate: Date?
    private var lastPushedStepIndex: Int?
    private var lastPushedStepTitle: String?
    private var lastPushedPaused: Bool?
    #endif

    private init() {}

    nonisolated deinit {}

    nonisolated static func formattedCountdown(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    nonisolated static func clampedProgress(_ value: Double) -> Double {
        value.isFinite ? min(1.0, max(0.0, value)) : 0.0
    }

    func start(
        kind: PracticeActivityKind,
        title: String,
        totalDurationSeconds: Int,
        stepTitle: String,
        stepIndex: Int,
        totalSteps: Int,
        remainingSeconds: Int
    ) {
        #if canImport(ActivityKit)
        endStrayActivities()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let safeRemaining = max(0, remainingSeconds)
        let safeTotal = max(1, totalDurationSeconds)
        let normalizedStepIndex = max(1, stepIndex)
        let normalizedTotalSteps = max(1, totalSteps)
        let now = Date()
        let targetEndDate = safeRemaining > 0 ? now.addingTimeInterval(TimeInterval(safeRemaining)) : nil
        let initialState = PracticeActivityAttributes.ContentState(
            currentStepTitle: stepTitle,
            stepIndex: normalizedStepIndex,
            totalSteps: normalizedTotalSteps,
            remainingSeconds: safeRemaining,
            progress: 0.0,
            isPaused: false,
            targetEndDate: targetEndDate
        )
        let attributes = PracticeActivityAttributes(
            sessionId: UUID().uuidString,
            kind: kind,
            title: title,
            totalDurationSeconds: safeTotal
        )
        let staleDate = targetEndDate?.addingTimeInterval(60) ?? now.addingTimeInterval(300)
        let content = ActivityContent(state: initialState, staleDate: staleDate)

        do {
            let activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
            currentActivity = activity
            lastPushDate = now
            lastPushedStepIndex = normalizedStepIndex
            lastPushedStepTitle = stepTitle
            lastPushedPaused = false
        } catch {
            currentActivity = nil
            resetTracking()
        }
        #endif
    }

    func update(
        stepTitle: String,
        stepIndex: Int,
        totalSteps: Int,
        remainingSeconds: Int,
        progress: Double,
        isPaused: Bool
    ) {
        #if canImport(ActivityKit)
        guard let activity = currentActivity else { return }
        let now = Date()
        let normalizedStepIndex = max(1, stepIndex)
        let normalizedTotalSteps = max(1, totalSteps)
        let stepChanged = normalizedStepIndex != lastPushedStepIndex
            || stepTitle != lastPushedStepTitle
            || isPaused != lastPushedPaused
        let intervalElapsed = lastPushDate.map { now.timeIntervalSince($0) >= 5.0 } ?? true
        guard stepChanged || intervalElapsed else { return }

        let safeRemaining = max(0, remainingSeconds)
        let targetEndDate = (isPaused || safeRemaining == 0)
            ? nil
            : now.addingTimeInterval(TimeInterval(safeRemaining))
        let state = PracticeActivityAttributes.ContentState(
            currentStepTitle: stepTitle,
            stepIndex: normalizedStepIndex,
            totalSteps: normalizedTotalSteps,
            remainingSeconds: safeRemaining,
            progress: Self.clampedProgress(progress),
            isPaused: isPaused,
            targetEndDate: targetEndDate
        )
        let staleDate = isPaused
            ? now.addingTimeInterval(3600)
            : (targetEndDate?.addingTimeInterval(60) ?? now.addingTimeInterval(300))
        let content = ActivityContent(state: state, staleDate: staleDate)

        lastPushDate = now
        lastPushedStepIndex = normalizedStepIndex
        lastPushedStepTitle = stepTitle
        lastPushedPaused = isPaused

        Task {
            await activity.update(content)
        }
        #endif
    }

    func end() {
        #if canImport(ActivityKit)
        let activity = currentActivity
        currentActivity = nil
        resetTracking()
        guard let activity else { return }
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }

    #if canImport(ActivityKit)
    private func endStrayActivities() {
        let active = currentActivity
        currentActivity = nil
        resetTracking()
        let stray = Activity<PracticeActivityAttributes>.activities
        if let active {
            Task {
                await active.end(nil, dismissalPolicy: .immediate)
            }
        }
        for activity in stray where activity.id != active?.id {
            Task {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func resetTracking() {
        lastPushDate = nil
        lastPushedStepIndex = nil
        lastPushedStepTitle = nil
        lastPushedPaused = nil
    }
    #endif
}
