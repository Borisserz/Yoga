import Foundation
import Observation
internal import SwiftUI

// MARK: - Spotlight Step Definition

enum YogaSpotlightStep: Int, CaseIterable, Identifiable, Sendable {
    case dailyPlan = 0
    case sanctuary = 1
    case mindfulHub = 2
    case flowBuilder = 3
    case programsTab = 4
    case practiceStudio = 5
    case progressHeatmap = 6

    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .dailyPlan: return "sun.max.fill"
        case .sanctuary: return "leaf.fill"
        case .mindfulHub: return "sparkles"
        case .flowBuilder: return "slider.horizontal.3"
        case .programsTab: return "list.bullet.clipboard.fill"
        case .practiceStudio: return "camera.viewfinder"
        case .progressHeatmap: return "figure.stand"
        }
    }

    var title: String {
        switch self {
        case .dailyPlan: return L("Today's Adaptive Plan")
        case .sanctuary: return L("Living Sanctuary")
        case .mindfulHub: return L("tour.mindful_hub.title")
        case .flowBuilder: return L("tour.flow_builder.title")
        case .programsTab: return L("tour.programs.title")
        case .practiceStudio: return L("Practice & AI Camera")
        case .progressHeatmap: return L("tour.progress_heatmap.title")
        }
    }

    var description: String {
        switch self {
        case .dailyPlan:
            return L("Switch your energy level anytime to reshape today's poses and breathing.")
        case .sanctuary:
            return L("Every practice grows your 3D garden across six stages and unlocks collectible medals.")
        case .mindfulHub:
            return L("tour.mindful_hub.desc")
        case .flowBuilder:
            return L("tour.flow_builder.desc")
        case .programsTab:
            return L("tour.programs.desc")
        case .practiceStudio:
            return L("tour.practice_studio.desc")
        case .progressHeatmap:
            return L("tour.progress_heatmap.desc")
        }
    }

    var tag: String {
        L("%lld of %lld", rawValue + 1, YogaSpotlightStep.allCases.count)
    }

    var tabIndex: Int {
        switch self {
        case .dailyPlan, .sanctuary, .mindfulHub, .flowBuilder:
            return 0
        case .programsTab:
            return 1
        case .practiceStudio:
            return 2
        case .progressHeatmap:
            return 3
        }
    }

    var highlightsTabBarSlot: Int? {
        switch self {
        case .dailyPlan, .sanctuary, .mindfulHub, .flowBuilder:
            return nil
        case .programsTab:
            return 1
        case .practiceStudio:
            return 2
        case .progressHeatmap:
            return 3
        }
    }

    var scrollAnchorID: String? {
        switch self {
        case .dailyPlan: return "spotlight_daily_plan"
        case .sanctuary: return "spotlight_sanctuary"
        case .mindfulHub: return "spotlight_mindful_hub"
        case .flowBuilder: return "spotlight_flow_builder"
        case .programsTab, .practiceStudio, .progressHeatmap: return nil
        }
    }

    func ringCornerRadius(for paddedRect: CGRect) -> CGFloat {
        switch self {
        case .dailyPlan, .sanctuary, .mindfulHub, .flowBuilder:
            return 28
        case .programsTab, .practiceStudio, .progressHeatmap:
            return min(paddedRect.height / 2, 26)
        }
    }
}

// MARK: - Preference Key

struct YogaSpotlightFramePreferenceKey: PreferenceKey {
    static let defaultValue: [YogaSpotlightStep: CGRect] = [:]

    static func reduce(value: inout [YogaSpotlightStep: CGRect], nextValue: () -> [YogaSpotlightStep: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

// MARK: - Tour Manager

@MainActor
@Observable
final class YogaSpotlightTourManager {
    static let shared = YogaSpotlightTourManager()
    static let storageKey = "yoga_completed_spotlight_tour_v1"

    var isTourActive = false
    var currentStep: YogaSpotlightStep = .dailyPlan
    var targetFrames: [YogaSpotlightStep: CGRect] = [:]
    var tabFrames: [Int: CGRect] = [:]

    var practiceTabFrame: CGRect { tabFrames[2] ?? .zero }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // Opt out of Swift 6.2 synthesized isolated deinit, which can abort in swift_task_deinitOnExecutorImpl on Simulator.
    nonisolated deinit {}

    var hasCompletedTour: Bool {
        get { defaults.bool(forKey: Self.storageKey) }
        set { defaults.set(newValue, forKey: Self.storageKey) }
    }

    func startIfNeeded() {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        guard !hasCompletedTour, !isTourActive else { return }
        currentStep = .dailyPlan
        let anim: Animation? = UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.3)
        withAnimation(anim) {
            isTourActive = true
        }
    }

    func restartTour() {
        hasCompletedTour = false
        currentStep = .dailyPlan
        let anim: Animation? = UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.3)
        withAnimation(anim) {
            isTourActive = true
        }
    }

    func nextStep() {
        if let next = YogaSpotlightStep(rawValue: currentStep.rawValue + 1) {
            let anim: Animation? = UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.38, dampingFraction: 0.84)
            withAnimation(anim) {
                currentStep = next
            }
        } else {
            finishTour()
        }
    }

    func previousStep() {
        if let prev = YogaSpotlightStep(rawValue: currentStep.rawValue - 1) {
            let anim: Animation? = UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.38, dampingFraction: 0.84)
            withAnimation(anim) {
                currentStep = prev
            }
        }
    }

    func finishTour() {
        hasCompletedTour = true
        let anim: Animation? = UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.25)
        withAnimation(anim) {
            isTourActive = false
        }
    }

    func reset() {
        defaults.removeObject(forKey: Self.storageKey)
        isTourActive = false
        currentStep = .dailyPlan
    }
}
