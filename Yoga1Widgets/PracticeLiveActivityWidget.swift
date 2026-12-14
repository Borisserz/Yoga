#if canImport(ActivityKit)
import ActivityKit
import Foundation
import SwiftUI
import WidgetKit

private enum LiveActivityDeepLink {
    static let startToday = URL(string: "yoga1://start-today")
}

private enum LiveActivityColors {
    static let background = Color(red: 0.07, green: 0.09, blue: 0.08)
    static let sage = Color(red: 0.659, green: 0.722, blue: 0.600)
    static let terracotta = Color(red: 0.769, green: 0.482, blue: 0.357)
    static let primaryText = Color(red: 0.957, green: 0.969, blue: 0.961)
    static let secondaryText = Color(red: 0.667, green: 0.722, blue: 0.694)
}

struct PracticeLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PracticeActivityAttributes.self) { context in
            lockScreenBanner(context: context)
                .activityBackgroundTint(LiveActivityColors.background.opacity(0.92))
                .activitySystemActionForegroundColor(LiveActivityColors.sage)
                .widgetURL(LiveActivityDeepLink.startToday)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.attributes.kind.symbolName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(LiveActivityColors.sage)
                        Text(context.attributes.title)
                            .font(.system(size: 13, weight: .semibold, design: .serif))
                            .foregroundStyle(LiveActivityColors.primaryText)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    countdownBadge(state: context.state)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(context.state.currentStepTitle)
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(LiveActivityColors.primaryText)
                                .lineLimit(1)

                            Spacer(minLength: 4)

                            if context.state.totalSteps > 1 {
                                Text("\(context.state.stepIndex)/\(context.state.totalSteps)")
                                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(LiveActivityColors.secondaryText)
                            }
                        }

                        ProgressView(value: clampedProgress(context.state.progress))
                            .tint(context.state.isPaused ? LiveActivityColors.terracotta : LiveActivityColors.sage)
                    }
                    .padding(.top, 2)
                }
            } compactLeading: {
                Image(systemName: context.attributes.kind.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LiveActivityColors.sage)
            } compactTrailing: {
                compactTrailingTimer(state: context.state)
            } minimal: {
                Image(systemName: context.attributes.kind.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LiveActivityColors.sage)
            }
            .widgetURL(LiveActivityDeepLink.startToday)
        }
    }

    private func lockScreenBanner(context: ActivityViewContext<PracticeActivityAttributes>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(LiveActivityColors.sage.opacity(0.18))
                        .frame(width: 34, height: 34)
                    Image(systemName: context.attributes.kind.symbolName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(LiveActivityColors.sage)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(context.attributes.title)
                            .font(.system(size: 14, weight: .semibold, design: .serif))
                            .foregroundStyle(LiveActivityColors.primaryText)
                            .lineLimit(1)

                        if context.state.totalSteps > 1 {
                            Text("\(context.state.stepIndex)/\(context.state.totalSteps)")
                                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(LiveActivityColors.sage)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(LiveActivityColors.sage.opacity(0.16), in: Capsule())
                        }
                    }

                    Text(context.state.currentStepTitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(LiveActivityColors.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                countdownBadge(state: context.state)
            }

            ProgressView(value: clampedProgress(context.state.progress))
                .tint(context.state.isPaused ? LiveActivityColors.terracotta : LiveActivityColors.sage)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(LiveActivityColors.background)
    }

    @ViewBuilder
    private func countdownBadge(state: PracticeActivityAttributes.ContentState) -> some View {
        let now = Date()
        if !state.isPaused, let end = state.targetEndDate, end > now {
            Text(timerInterval: now...end, countsDown: true)
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(LiveActivityColors.primaryText)
                .multilineTextAlignment(.trailing)
        } else {
            HStack(spacing: 4) {
                if state.isPaused {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(LiveActivityColors.terracotta)
                }
                Text(formattedTime(state.remainingSeconds))
                    .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(LiveActivityColors.primaryText)
            }
        }
    }

    @ViewBuilder
    private func compactTrailingTimer(state: PracticeActivityAttributes.ContentState) -> some View {
        let now = Date()
        if !state.isPaused, let end = state.targetEndDate, end > now {
            Text(timerInterval: now...end, countsDown: true)
                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(LiveActivityColors.primaryText)
                .frame(maxWidth: 52)
        } else {
            HStack(spacing: 2) {
                if state.isPaused {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(LiveActivityColors.terracotta)
                }
                Text(formattedTime(state.remainingSeconds))
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(LiveActivityColors.primaryText)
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
