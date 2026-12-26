#if canImport(ActivityKit)
import ActivityKit
import Foundation
import SwiftUI
import WidgetKit

private enum LiveActivityDeepLink {
    static let activePractice = URL(string: "yoga1://active-practice")
    static let breathing = URL(string: "yoga1://breathing")
}

private enum LiveActivityColors {
    static let background = Color(red: 0.110, green: 0.110, blue: 0.118)
    static let sage = Color(red: 0.204, green: 0.776, blue: 0.596)         // #34C698
    static let breathTeal = Color(red: 0.251, green: 0.796, blue: 0.878)   // #40CBE0
    static let pausedAmber = Color(red: 1.0, green: 0.624, blue: 0.039)    // #FF9F0A
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.65)
}

struct PracticeLiveActivityWidget: Widget {
    private var widgetLocale: Locale {
        switch WidgetDataStore.sharedDefaults().string(forKey: "yoga_selected_language_v1") {
        case "en": return Locale(identifier: "en")
        case "ru": return Locale(identifier: "ru")
        default: return .autoupdatingCurrent
        }
    }

    private func activeTint(for kind: PracticeActivityKind) -> Color {
        kind == .breathing ? LiveActivityColors.breathTeal : LiveActivityColors.sage
    }

    private func deepLink(for kind: PracticeActivityKind) -> URL? {
        kind == .breathing ? LiveActivityDeepLink.breathing : LiveActivityDeepLink.activePractice
    }

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PracticeActivityAttributes.self) { context in
            let tint = activeTint(for: context.attributes.kind)
            lockScreenBanner(context: context, tint: tint)
                .environment(\.locale, widgetLocale)
                .activityBackgroundTint(LiveActivityColors.background.opacity(0.92))
                .activitySystemActionForegroundColor(tint)
                .widgetURL(deepLink(for: context.attributes.kind))
        } dynamicIsland: { context in
            let tint = activeTint(for: context.attributes.kind)
            let isBreathing = context.attributes.kind == .breathing

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.attributes.kind.symbolName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(tint)
                        Text(context.attributes.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LiveActivityColors.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    .environment(\.locale, widgetLocale)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    countdownBadge(state: context.state, isStale: context.isStale)
                        .environment(\.locale, widgetLocale)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            if context.isStale {
                                Text("Session paused")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(LiveActivityColors.pausedAmber)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.78)
                            } else {
                                HStack(spacing: 6) {
                                    if isBreathing {
                                        Circle()
                                            .fill(tint)
                                            .frame(width: 8, height: 8)
                                    }
                                    Text(context.state.currentStepTitle)
                                        .font(.system(size: 13, weight: isBreathing ? .semibold : .medium))
                                        .foregroundStyle(isBreathing ? tint : LiveActivityColors.primaryText)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.78)
                                }
                            }

                            Spacer(minLength: 4)

                            if context.state.totalSteps > 1 {
                                Text(verbatim: "\(context.state.stepIndex)/\(context.state.totalSteps)")
                                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(LiveActivityColors.secondaryText)
                            }
                        }

                        ProgressView(value: clampedProgress(context.state.progress))
                            .tint(
                                (context.state.isPaused || context.isStale)
                                    ? LiveActivityColors.pausedAmber
                                    : tint
                            )
                    }
                    .padding(.top, 2)
                    .environment(\.locale, widgetLocale)
                }
            } compactLeading: {
                if isBreathing {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(tint)
                            .frame(width: 8, height: 8)
                        Text(context.state.currentStepTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(tint)
                            .lineLimit(1)
                            .frame(maxWidth: 46)
                    }
                    .environment(\.locale, widgetLocale)
                } else {
                    Image(systemName: context.attributes.kind.symbolName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tint)
                }
            } compactTrailing: {
                compactTrailingTimer(state: context.state, isStale: context.isStale)
                    .environment(\.locale, widgetLocale)
            } minimal: {
                Image(systemName: context.attributes.kind.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .widgetURL(deepLink(for: context.attributes.kind))
        }
    }

    private func lockScreenBanner(context: ActivityViewContext<PracticeActivityAttributes>, tint: Color) -> some View {
        let isBreathing = context.attributes.kind == .breathing

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(0.18))
                        .frame(width: 34, height: 34)
                    Image(systemName: context.attributes.kind.symbolName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(context.attributes.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(LiveActivityColors.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)

                        if context.state.totalSteps > 1 {
                            Text(verbatim: "\(context.state.stepIndex)/\(context.state.totalSteps)")
                                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(tint)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(tint.opacity(0.16), in: Capsule())
                        }
                    }

                    if context.isStale {
                        Text("Session paused")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(LiveActivityColors.pausedAmber)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    } else {
                        Text(context.state.currentStepTitle)
                            .font(.system(size: 12, weight: isBreathing ? .semibold : .medium))
                            .foregroundStyle(isBreathing ? tint : LiveActivityColors.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                }

                Spacer(minLength: 6)

                countdownBadge(state: context.state, isStale: context.isStale)
            }

            ProgressView(value: clampedProgress(context.state.progress))
                .tint(
                    (context.state.isPaused || context.isStale)
                        ? LiveActivityColors.pausedAmber
                        : tint
                )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    @ViewBuilder
    private func countdownBadge(state: PracticeActivityAttributes.ContentState, isStale: Bool) -> some View {
        let now = Date()
        if !isStale, !state.isPaused, let end = state.targetEndDate, end > now {
            Text(timerInterval: now...end, countsDown: true)
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(LiveActivityColors.primaryText)
                .multilineTextAlignment(.trailing)
        } else {
            HStack(spacing: 4) {
                if state.isPaused || isStale {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(LiveActivityColors.pausedAmber)
                }
                Text(verbatim: formattedTime(state.remainingSeconds))
                    .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(LiveActivityColors.primaryText)
            }
        }
    }

    @ViewBuilder
    private func compactTrailingTimer(state: PracticeActivityAttributes.ContentState, isStale: Bool) -> some View {
        let now = Date()
        if !isStale, !state.isPaused, let end = state.targetEndDate, end > now {
            Text(timerInterval: now...end, countsDown: true)
                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(LiveActivityColors.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: 52)
        } else {
            HStack(spacing: 2) {
                if state.isPaused || isStale {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(LiveActivityColors.pausedAmber)
                }
                Text(verbatim: formattedTime(state.remainingSeconds))
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(LiveActivityColors.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    private func clampedProgress(_ value: Double) -> Double {
        value.isFinite ? min(1.0, max(0.0, value)) : 0.0
    }

    private func formattedTime(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }
}
#endif
