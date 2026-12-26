import Foundation
internal import SwiftUI

/// Clean native daily practice hero card with zero nested borders or glass-on-card layers.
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
    var onSelectPose: ((YogaPose) -> Void)?

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let poseAnimationID = plan.poses.map(\.key)
        let motion = SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)

        VStack(alignment: .leading, spacing: 16) {
            headerSection(palette: palette)
            whySection(palette: palette)
            posesList(palette: palette)
            startButton(palette: palette)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
        .animation(motion, value: plan.title)
        .animation(motion, value: poseAnimationID)
    }
}

private extension TodayPlanCardView {
    func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                styleSelectorPill(palette: palette)
                Spacer(minLength: 4)
                Label(L("%lld min", plan.totalMinutes), systemImage: "clock")
                    .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .contentTransition(reduceMotion ? .identity : .numericText())

                if let onShuffle {
                    Button(action: onShuffle) {
                        Image(systemName: "shuffle")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 32, height: 32)
                            .background(palette.subtleFill, in: Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.tactile)
                    .padding(.vertical, -6)
                    .padding(.trailing, -6)
                    .accessibilityLabel(L("Try another routine"))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(plan.title)
                    .font(SanctuaryFont.heroTitle)
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                Text(plan.subtitle ?? L("Today's Practice"))
                    .font(SanctuaryFont.rowSubtitle)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)

                if !plan.rationaleChips.isEmpty {
                    Text(plan.rationaleChips.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                        .padding(.top, 2)
                }
            }
        }
    }

    @ViewBuilder
    func styleSelectorPill(palette: SanctuaryPalette) -> some View {
        let label = HStack(spacing: 5) {
            Image(systemName: plan.symbolName ?? "figure.yoga")
                .font(.system(size: 12, weight: .semibold))
            Text(plan.styleBadge ?? L("Today's Practice"))
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            if onSelectArchetype != nil {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
            }
        }
        .foregroundStyle(palette.primaryAccent)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(palette.accentSurface, in: Capsule())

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
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .padding(.vertical, -8)
        } else {
            label
        }
    }

    func whySection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                let anim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)
                withAnimation(anim) {
                    expandedWhy.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Text("Why this practice?")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(palette.primaryAccent)
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(expandedWhy ? 90 : 0))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                    Spacer()
                }
                .frame(minHeight: 32)
                .contentShape(Rectangle())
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
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .transition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    func posesList(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(palette.border)

            ForEach(Array(plan.poses.enumerated()), id: \.element.id) { index, pose in
                poseRow(index: index + 1, pose: pose, palette: palette)
                if index < plan.poses.count - 1 || plan.breath != nil {
                    Divider()
                        .overlay(palette.border)
                        .padding(.leading, 74)
                }
            }

            if let breath = plan.breath {
                breathRow(index: plan.poses.count + 1, breath: breath, palette: palette)
            }
        }
    }

    func poseRow(index: Int, pose: YogaPose, palette: SanctuaryPalette) -> some View {
        let howTo = YogaPoseAIContent.getAnalysis(for: pose.key).technique

        return HStack(spacing: 10) {
            Button {
                onSelectPose?(pose)
            } label: {
                HStack(spacing: 12) {
                    Text("\(index)")
                        .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(palette.textTertiary)
                        .frame(width: 18, alignment: .leading)

                    AnimatedPoseView(pose: pose, size: 44, animateFrames: false)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(pose.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)

                            Text(L("%lld sec", pose.holdSeconds))
                                .font(.system(.caption, design: .rounded).weight(.medium).monospacedDigit())
                                .foregroundStyle(palette.primaryAccent)
                                .fixedSize()
                        }

                        Text(howTo)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(onSelectPose == nil)

            PoseInlineAudioButton(pose: pose, palette: palette)
        }
        .padding(.vertical, 8)
    }

    func breathRow(index: Int, breath: BreathPattern, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            Text("\(index)")
                .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.textTertiary)
                .frame(width: 18, alignment: .leading)

            ZStack {
                RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous)
                    .fill(palette.breathTeal.opacity(palette.isDark ? 0.18 : 0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: "wind")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(palette.breathTeal)
            }

            Text(breath.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 8)

            Text(L("%lld Rounds", breath.rounds))
                .font(.system(.footnote, design: .rounded).weight(.medium).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.vertical, 9)
    }

    func startButton(palette: SanctuaryPalette) -> some View {
        Button(action: onStart) {
            Label("Start practice", systemImage: "play.fill")
                .font(.headline)
                .foregroundStyle(palette.onPrimaryAccent)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(palette.primaryAccent, in: Capsule())
        }
        .buttonStyle(.tactile)
    }
}
