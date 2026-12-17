import Foundation
internal import SwiftUI

/// Adaptive daily practice hero card with Dual Sanctuary styling, Liquid Glass, style menu, and shuffle.
struct TodayPlanCardView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let plan: DailyPlan
    let onStart: () -> Void
    @Binding var expandedWhy: Bool
    var selectedArchetype: DailyPracticeArchetype?
    var onShuffle: (() -> Void)?
    var onSelectArchetype: ((DailyPracticeArchetype?) -> Void)?

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let cardTint = (palette.isDark ? (plan.gradient.first ?? palette.primaryAccent) : palette.primaryAccent)
            .opacity(palette.isDark ? 0.14 : 0.08)
        let poseAnimationID = plan.poses.map(\.key)

        VStack(alignment: .leading, spacing: 14) {
            headerSection(palette: palette)
            whySection(palette: palette)
            chipsRow(palette: palette)
            posesList(palette: palette)
            startButton(palette: palette)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryGlass(cornerRadius: SanctuaryRadius.hero, tint: cardTint)
        .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82), value: plan.title)
        .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82), value: poseAnimationID)
    }
}

private extension TodayPlanCardView {
    func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                styleSelectorPill(palette: palette)
                Spacer(minLength: 4)
                Label(L("%lld min", plan.totalMinutes), systemImage: "clock")
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.primaryAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))

                if let onShuffle {
                    Button(action: onShuffle) {
                        Image(systemName: "shuffle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 32, height: 32)
                            .sanctuaryGlass(cornerRadius: 16, interactive: true)
                    }
                    .buttonStyle(.tactile)
                    .accessibilityLabel(L("Try another routine"))
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(plan.title)
                    .font(SanctuaryFont.serifTitle(24))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.84)
                Text(plan.subtitle ?? L("Today's Practice"))
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.88)
            }
        }
    }

    @ViewBuilder
    func styleSelectorPill(palette: SanctuaryPalette) -> some View {
        let label = HStack(spacing: 5) {
            Image(systemName: plan.symbolName ?? "sparkles")
                .font(.system(size: 11, weight: .bold))
            Text(plan.styleBadge ?? L("Today's Practice"))
                .font(SanctuaryFont.roundedCaption(11))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            if onSelectArchetype != nil {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
            }
        }
        .foregroundStyle(palette.primaryAccent)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(palette.primaryAccent.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))

        if let onSelectArchetype {
            Menu {
                Button {
                    onSelectArchetype(nil)
                } label: {
                    HStack {
                        Label(L("Auto-picked for today"), systemImage: "wand.and.stars")
                        if selectedArchetype == nil {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }

                ForEach(PracticeIntensity.allCases) { groupIntensity in
                    Section(groupIntensity.title) {
                        ForEach(DailyPracticeArchetype.archetypes(for: groupIntensity, includeEaseBack: false)) { arch in
                            Button {
                                onSelectArchetype(arch)
                            } label: {
                                HStack {
                                    Label(arch.title, systemImage: arch.symbolName)
                                    if plan.archetype == arch {
                                        Spacer()
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    }
                }
            } label: {
                label
            }
        } else {
            label
        }
    }

    func whySection(palette: SanctuaryPalette) -> some View {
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
                        plan.goalLabel ?? plan.rationaleChips.first ?? "",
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

    func chipsRow(palette: SanctuaryPalette) -> some View {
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

    func posesList(palette: SanctuaryPalette) -> some View {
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

    func poseRow(index: Int, pose: YogaPose, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            stepBadge(index: index, palette: palette)

            AnimatedPoseView(pose: pose, size: 36, animateFrames: false)
                .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                .shadow(color: pose.gradient.first?.opacity(0.25) ?? .clear, radius: 4)

            Text(pose.name)
                .font(SanctuaryFont.roundedBody(14).weight(.semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            Spacer()

            Text(L("%lld sec", pose.holdSeconds))
                .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
        }
    }

    func breathRow(index: Int, breath: BreathPattern, palette: SanctuaryPalette) -> some View {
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
                .minimumScaleFactor(0.82)

            Spacer()

            Text(L("%lld Rounds", breath.rounds))
                .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
        }
    }

    func stepBadge(index: Int, palette: SanctuaryPalette) -> some View {
        Text("\(index)")
            .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
            .foregroundStyle(palette.primaryAccent)
            .frame(width: 22, height: 22)
            .background(palette.primaryAccent.opacity(0.14), in: Circle())
            .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
    }

    func startButton(palette: SanctuaryPalette) -> some View {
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
