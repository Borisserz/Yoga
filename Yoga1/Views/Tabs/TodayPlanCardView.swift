import Foundation
internal import SwiftUI

/// Adaptive daily practice hero card with Dual Sanctuary styling, Liquid Glass, and 3D specular tilt.
struct TodayPlanCardView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let plan: DailyPlan
    let onStart: () -> Void
    @Binding var expandedWhy: Bool

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let cardTint = (plan.gradient.first ?? palette.primaryAccent).opacity(palette.isDark ? 0.14 : 0.10)

        VStack(alignment: .leading, spacing: 18) {
            headerSection(palette: palette)
            whySection(palette: palette)
            chipsRow(palette: palette)
            posesList(palette: palette)
            startButton(palette: palette)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryGlass(cornerRadius: 28, tint: cardTint)
        .card3DTilt(maxTilt: 10, cornerRadius: 28, specularGlare: true)
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.title)
                    .font(SanctuaryFont.serifTitle(24))
                    .foregroundStyle(palette.textPrimary)
                Text("Today's Practice")
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: 8)
            Label(L("%lld min", plan.totalMinutes), systemImage: "clock")
                .font(SanctuaryFont.roundedCaption(12))
                .foregroundStyle(palette.primaryAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
        }
    }

    private func whySection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                let anim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75)
                withAnimation(anim) {
                    expandedWhy.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(palette.primaryAccent)
                    Text("Why this practice?")
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(expandedWhy ? 90 : 0))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .buttonStyle(.plain)

            if expandedWhy {
                Text(
                    L(
                        "Tailored to your goal of %@, your focus on %@, and today's energy.",
                        plan.rationaleChips.first ?? "",
                        plan.focusLabel
                    )
                )
                .font(SanctuaryFont.roundedBody(12))
                .foregroundStyle(palette.textSecondary)
                .padding(.top, 2)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(
            palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.72),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private func chipsRow(palette: SanctuaryPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(plan.rationaleChips.enumerated()), id: \.offset) { _, chip in
                    Text(chip)
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            palette.elevatedSurface.opacity(palette.isDark ? 0.75 : 0.85),
                            in: Capsule()
                        )
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                }
            }
        }
    }

    private func posesList(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(plan.poses.enumerated()), id: \.element.id) { index, pose in
                poseRow(index: index + 1, pose: pose, palette: palette)
            }
            if let breath = plan.breath {
                breathRow(index: plan.poses.count + 1, breath: breath, palette: palette)
            }
        }
        .padding(14)
        .background(
            palette.secondaryBackground.opacity(palette.isDark ? 0.45 : 0.58),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private func poseRow(index: Int, pose: YogaPose, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            stepBadge(index: index, palette: palette)

            AnimatedPoseView(pose: pose, size: 36)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                .shadow(color: pose.gradient.first?.opacity(0.25) ?? .clear, radius: 4)

            Text(pose.name)
                .font(SanctuaryFont.roundedBody(14).weight(.semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)

            Spacer()

            Text(L("%lld sec", pose.holdSeconds))
                .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
        }
    }

    private func breathRow(index: Int, breath: BreathPattern, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            stepBadge(index: index, palette: palette)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [breath.color.opacity(0.32), breath.color.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)
                Image(systemName: "wind")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(breath.color)
            }
            .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))

            Text(breath.title)
                .font(SanctuaryFont.roundedBody(14).weight(.semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)

            Spacer()
        }
    }

    private func stepBadge(index: Int, palette: SanctuaryPalette) -> some View {
        Text("\(index)")
            .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
            .foregroundStyle(palette.primaryAccent)
            .frame(width: 22, height: 22)
            .background(palette.primaryAccent.opacity(0.14), in: Circle())
            .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
    }

    private func startButton(palette: SanctuaryPalette) -> some View {
        Button(action: onStart) {
            Label("Start practice", systemImage: "play.fill")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.isDark ? Color.black : Color.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [palette.primaryAccent, palette.primaryAccent.opacity(0.86)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(palette.isDark ? 0.32 : 0.45), lineWidth: 1)
                )
                .shadow(color: palette.primaryAccent.opacity(palette.isDark ? 0.36 : 0.24), radius: 12, y: 5)
        }
        .buttonStyle(.tactile)
    }
}
