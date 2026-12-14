import Foundation
import Observation
#if canImport(ActivityKit)
import ActivityKit
#endif

nonisolated struct PracticeActivityStartConfig: Sendable {
    let kind: PracticeActivityKind
    let title: String
    let totalDurationSeconds: Int
    let stepTitle: String
    let stepIndex: Int
    let totalSteps: Int
    let remainingSeconds: Int
    let initialProgress: Double
    let isPaused: Bool

    init(
        kind: PracticeActivityKind,
        title: String,
        totalDurationSeconds: Int,
        stepTitle: String,
        stepIndex: Int,
        totalSteps: Int,
        remainingSeconds: Int,
        initialProgress: Double = 0.0,
        isPaused: Bool = false
    ) {
        self.kind = kind
        self.title = title
        self.totalDurationSeconds = totalDurationSeconds
        self.stepTitle = stepTitle
        self.stepIndex = stepIndex
        self.totalSteps = totalSteps
        self.remainingSeconds = remainingSeconds
        self.initialProgress = initialProgress
        self.isPaused = isPaused
    }
}

nonisolated struct PracticeActivityStateUpdate: Sendable {
    let stepTitle: String
    let stepIndex: Int
    let totalSteps: Int
    let remainingSeconds: Int
    let progress: Double
    let isPaused: Bool
}

@MainActor
@Observable
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private(set) var activeSessionToken: UUID?

    #if canImport(ActivityKit)
    private var currentActivityID: String?
    private var operationChain: Task<Void, Never>?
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

    nonisolated static func shouldThrottleUpdate(
        now: Date,
        lastPushDate: Date?,
        stepChanged: Bool,
        pauseChanged: Bool
    ) -> Bool {
        if stepChanged || pauseChanged { return false }
        guard let lastPushDate else { return false }
        return now.timeIntervalSince(lastPushDate) < 5.0
    }

    @discardableResult
    func start(_ config: PracticeActivityStartConfig) -> UUID {
        let token = UUID()
        activeSessionToken = token

        #if canImport(ActivityKit)
        let now = Date()
        let normalizedStepIndex = max(1, config.stepIndex)
        let normalizedTotalSteps = max(1, config.totalSteps)
        lastPushDate = now
        lastPushedStepIndex = normalizedStepIndex
        lastPushedStepTitle = config.stepTitle
        lastPushedPaused = config.isPaused

        enqueueOperation { [weak self] in
            guard let self else { return }
            self.currentActivityID = nil
            await Self.performEndAll()
            guard self.activeSessionToken == token else { return }
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

            let requestTime = Date()
            let safeRemaining = max(0, config.remainingSeconds)
            let safeTotal = max(1, config.totalDurationSeconds)
            let targetEndDate = (config.isPaused || safeRemaining == 0)
                ? nil
                : requestTime.addingTimeInterval(TimeInterval(safeRemaining))
            let initialState = PracticeActivityAttributes.ContentState(
                currentStepTitle: config.stepTitle,
                stepIndex: normalizedStepIndex,
                totalSteps: normalizedTotalSteps,
                remainingSeconds: safeRemaining,
                progress: Self.clampedProgress(config.initialProgress),
                isPaused: config.isPaused,
                targetEndDate: targetEndDate
            )
            let attributes = PracticeActivityAttributes(
                sessionId: token.uuidString,
                kind: config.kind,
                title: config.title,
                totalDurationSeconds: safeTotal
            )
            let staleDate = config.isPaused
                ? requestTime.addingTimeInterval(3600)
                : (targetEndDate?.addingTimeInterval(60) ?? requestTime.addingTimeInterval(300))
            let content = ActivityContent(state: initialState, staleDate: staleDate)

            do {
                let activityID = try Self.performRequest(attributes: attributes, content: content)
                if self.activeSessionToken == token {
                    self.currentActivityID = activityID
                } else {
                    await Self.performEnd(activityID: activityID)
                }
            } catch {
                if self.activeSessionToken == token {
                    self.currentActivityID = nil
                    self.resetTracking()
                }
            }
        }
        #endif

        return token
    }

    func update(_ stateUpdate: PracticeActivityStateUpdate, token: UUID?) {
        #if canImport(ActivityKit)
        guard let token, token == activeSessionToken else { return }
        let now = Date()
        let normalizedStepIndex = max(1, stateUpdate.stepIndex)
        let normalizedTotalSteps = max(1, stateUpdate.totalSteps)
        let stepChanged = normalizedStepIndex != lastPushedStepIndex || stateUpdate.stepTitle != lastPushedStepTitle
        let pauseChanged = stateUpdate.isPaused != lastPushedPaused
        guard !Self.shouldThrottleUpdate(
            now: now,
            lastPushDate: lastPushDate,
            stepChanged: stepChanged,
            pauseChanged: pauseChanged
        ) else {
            return
        }

        lastPushDate = now
        lastPushedStepIndex = normalizedStepIndex
        lastPushedStepTitle = stateUpdate.stepTitle
        lastPushedPaused = stateUpdate.isPaused

        let safeRemaining = max(0, stateUpdate.remainingSeconds)
        let targetEndDate = (stateUpdate.isPaused || safeRemaining == 0)
            ? nil
            : now.addingTimeInterval(TimeInterval(safeRemaining))
        let state = PracticeActivityAttributes.ContentState(
            currentStepTitle: stateUpdate.stepTitle,
            stepIndex: normalizedStepIndex,
            totalSteps: normalizedTotalSteps,
            remainingSeconds: safeRemaining,
            progress: Self.clampedProgress(stateUpdate.progress),
            isPaused: stateUpdate.isPaused,
            targetEndDate: targetEndDate
        )
        let staleDate = stateUpdate.isPaused
            ? now.addingTimeInterval(3600)
            : (targetEndDate?.addingTimeInterval(60) ?? now.addingTimeInterval(300))
        let content = ActivityContent(state: state, staleDate: staleDate)

        enqueueOperation { [weak self] in
            guard let self, self.activeSessionToken == token, let activityID = self.currentActivityID else { return }
            await Self.performUpdate(activityID: activityID, content: content)
        }
        #endif
    }

    @discardableResult
    func end(token: UUID?) -> Bool {
        guard let token, token == activeSessionToken else { return false }
        activeSessionToken = nil

        #if canImport(ActivityKit)
        resetTracking()
        enqueueOperation { [weak self] in
            guard let self else { return }
            self.currentActivityID = nil
            await Self.performEndAll()
        }
        #endif

        return true
    }

    func endAllIfNeeded() {
        activeSessionToken = nil

        #if canImport(ActivityKit)
        resetTracking()
        enqueueOperation { [weak self] in
            guard let self else { return }
            self.currentActivityID = nil
            await Self.performEndAll()
        }
        #endif
    }

    #if canImport(ActivityKit)
    private func enqueueOperation(_ work: @escaping @MainActor () async -> Void) {
        let previous = operationChain
        operationChain = Task { @MainActor in
            await previous?.value
            await work()
        }
    }

    private func resetTracking() {
        lastPushDate = nil
        lastPushedStepIndex = nil
        lastPushedStepTitle = nil
        lastPushedPaused = nil
    }

    nonisolated private static func performRequest(
        attributes: PracticeActivityAttributes,
        content: ActivityContent<PracticeActivityAttributes.ContentState>
    ) throws -> String {
        let activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
        return activity.id
    }

    nonisolated private static func performUpdate(
        activityID: String,
        content: ActivityContent<PracticeActivityAttributes.ContentState>
    ) async {
        guard let activity = Activity<PracticeActivityAttributes>.activities.first(where: { $0.id == activityID }) else {
            return
        }
        await activity.update(content)
    }

    nonisolated private static func performEnd(activityID: String) async {
        guard let activity = Activity<PracticeActivityAttributes>.activities.first(where: { $0.id == activityID }) else {
            return
        }
        await activity.end(nil, dismissalPolicy: .immediate)
    }

    nonisolated private static func performEndAll() async {
        for activity in Activity<PracticeActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
    #endif
}
