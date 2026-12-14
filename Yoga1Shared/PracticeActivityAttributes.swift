import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

nonisolated enum PracticeActivityKind: String, Codable, Hashable, Sendable {
    case yoga
    case breathing
    case meditation
    case aiCamera

    var symbolName: String {
        switch self {
        case .yoga: return "figure.yoga"
        case .breathing: return "wind"
        case .meditation: return "sparkles"
        case .aiCamera: return "camera.viewfinder"
        }
    }
}

#if canImport(ActivityKit)
nonisolated struct PracticeActivityAttributes: ActivityAttributes, Sendable {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        var currentStepTitle: String
        var stepIndex: Int
        var totalSteps: Int
        var remainingSeconds: Int
        var progress: Double
        var isPaused: Bool
        var targetEndDate: Date?
    }

    var sessionId: String
    var kind: PracticeActivityKind
    var title: String
    var totalDurationSeconds: Int
}
#endif
