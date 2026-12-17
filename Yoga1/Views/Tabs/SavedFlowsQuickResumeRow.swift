import Foundation
import SwiftData
internal import SwiftUI

// MARK: - Saved Flows Quick Resume Row

/// Horizontal quick-resume strip of user-created custom flows on `TodayView`.
struct SavedFlowsQuickResumeRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let flows: [CustomFlowModel]
    let onLaunch: (CustomFlowModel) -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Text("Your Saved Flows")
                .font(SanctuaryFont.roundedTitle(15))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(flows, id: \.flowId) { flow in
                        SavedFlowQuickResumeCard(flow: flow, palette: palette) {
                            onLaunch(flow)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

private struct SavedFlowQuickResumeCard: View {
    let flow: CustomFlowModel
    let palette: SanctuaryPalette
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(palette.primaryAccent.opacity(0.16))
                        .frame(width: 36, height: 36)
                    Image(systemName: "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.primaryAccent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(flow.title)
                            .font(SanctuaryFont.roundedTitle(14))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        if flow.isAIGenerated {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(palette.secondaryAccent)
                        }
                    }
                    HStack(spacing: 5) {
                        Text(L("%lld min", flow.totalMinutes))
                        Text("•")
                        Text(L("%lld poses", flow.poseKeys.count))
                    }
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.inset, tint: palette.primaryAccent.opacity(palette.isDark ? 0.12 : 0.08))
        }
        .buttonStyle(.tactile)
        .accessibilityIdentifier("today.savedFlow.\(flow.flowId.uuidString)")
    }
}
