internal import SwiftUI

/// Clean Apple Fitness-style session completion summary (zero spinning sun flares, bokeh, or gradient CTA).
struct GuidedSessionCompletionCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let plan: DailyPlan
    let completedPoseCount: Int
    let awardedMinutes: Int
    let streakDays: Int
    let earnedXP: Int
    let totalXP: Int
    let previousStage: SanctuaryStage
    let onDone: () -> Void

    @State private var displayedXP = 0
    @State private var displayedTotalXP = 0
    @State private var shownStage: SanctuaryStage = .seedling
    @State private var growthBurstCounter = 0
    @State private var showEvolutionBadge = false
    @State private var ritualTask: Task<Void, Never>?
    @State private var showingReceiptShare = false

    private var palette: SanctuaryPalette {
        themeManager.palette(for: colorScheme)
    }

    init(
        plan: DailyPlan,
        completedPoseCount: Int,
        awardedMinutes: Int,
        streakDays: Int,
        earnedXP: Int = 0,
        totalXP: Int = 0,
        previousStage: SanctuaryStage = .seedling,
        onDone: @escaping () -> Void
    ) {
        self.plan = plan
        self.completedPoseCount = completedPoseCount
        self.awardedMinutes = awardedMinutes
        self.streakDays = streakDays
        self.earnedXP = earnedXP
        self.totalXP = totalXP
        self.previousStage = previousStage
        self.onDone = onDone
    }

    var body: some View {
        let currentStage = SanctuaryStage.stage(forXP: totalXP)
        let stageEvolved = currentStage.rawValue > previousStage.rawValue

        return ScrollView {
            VStack(spacing: 20) {
                // Live Post-Session "Grow Your Garden" Living 3D Ritual
                LivingSanctuaryIslandView(
                    stage: shownStage,
                    size: 156,
                    cornerRadius: 20,
                    palette: palette,
                    interactive: true,
                    enableGyro: true,
                    showHintPill: false,
                    isVisible: true,
                    stageProgress: shownStage.progress(forXP: displayedTotalXP),
                    growthTrigger: growthBurstCounter
                )
                .padding(.top, 6)

                VStack(spacing: 6) {
                    if stageEvolved && showEvolutionBadge {
                        Label("Sanctuary Evolved!", systemImage: "sparkles")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.streakFlame)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(palette.streakFlame.opacity(0.16), in: Capsule())
                            .transition(.scale(scale: 0.88).combined(with: .opacity))
                    }

                    Text("Practice Complete")
                        .font(.title.bold())
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(
                        earnedXP > 0
                            ? L("+%lld XP nurtured your %@", earnedXP, shownStage.title)
                            : L("You've completed your flow. Well done!")
                    )
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                }

                HStack(spacing: 0) {
                    completionStat(title: "Poses Completed", value: "\(completedPoseCount)", icon: "figure.yoga", tint: palette.primaryAccent)
                    Divider().overlay(palette.border).frame(height: 40)
                    completionStat(title: "Time Spent", value: L("%lld min", awardedMinutes), icon: "clock.fill", tint: palette.breathTeal)
                    if earnedXP > 0 {
                        Divider().overlay(palette.border).frame(height: 40)
                        completionStat(title: "XP", value: "+\(displayedXP)", icon: "sparkles", tint: palette.streakFlame)
                    }
                }
                .padding(.vertical, 14)
                .background(palette.elevatedSurface, in: RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))

                SanctuaryCompletionEvolutionBar(
                    totalXP: displayedTotalXP,
                    previousStage: previousStage,
                    palette: palette
                )

                if streakDays > 0 {
                    Label(L("%lld-Day Streak", streakDays), systemImage: "flame.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.streakFlame)
                }

                VStack(spacing: 10) {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        onDone()
                    } label: {
                        Text("Complete Flow")
                            .font(.headline)
                            .foregroundStyle(palette.onPrimaryAccent)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(palette.primaryAccent, in: Capsule())
                    }
                    .buttonStyle(.tactile)

                    Button {
                        HapticsManager.shared.playLightImpact()
                        showingReceiptShare = true
                    } label: {
                        Label("Share Receipt", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                            .background(palette.accentSurface, in: Capsule())
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(16)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .onAppear {
            let finalStage = SanctuaryStage.stage(forXP: totalXP)
            let startXP = max(0, totalXP - earnedXP)
            if reduceMotion {
                displayedXP = earnedXP
                displayedTotalXP = totalXP
                shownStage = finalStage
                showEvolutionBadge = finalStage.rawValue > previousStage.rawValue
            } else {
                shownStage = previousStage
                displayedTotalXP = startXP
                displayedXP = 0
                showEvolutionBadge = false
                ritualTask?.cancel()
                ritualTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(260))
                    guard !Task.isCancelled else { return }
                    growthBurstCounter += 1
                    withAnimation(SanctuaryMotion.smooth) {
                        displayedXP = earnedXP
                        displayedTotalXP = totalXP
                    }
                    HapticsManager.shared.playLightImpact()

                    if finalStage.rawValue > previousStage.rawValue {
                        try? await Task.sleep(for: .milliseconds(550))
                        guard !Task.isCancelled else { return }
                        withAnimation(SanctuaryMotion.celebrate) {
                            shownStage = finalStage
                            showEvolutionBadge = true
                        }
                        growthBurstCounter += 1
                        HapticsManager.shared.playSuccess()
                    }
                }
            }
        }
        .onDisappear {
            ritualTask?.cancel()
            ritualTask = nil
        }
        .sheet(isPresented: $showingReceiptShare) {
            SessionReceiptShareSheet(
                planTitle: plan.title,
                completedPoseCount: completedPoseCount,
                awardedMinutes: awardedMinutes,
                earnedXP: earnedXP,
                streakDays: streakDays,
                totalXP: totalXP
            )
        }
    }

    private func completionStat(title: LocalizedStringKey, value: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                Text(value)
                    .font(SanctuaryFont.roundedMetric(18))
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(reduceMotion ? .identity : .numericText())
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SanctuaryCompletionEvolutionBar: View {
    let totalXP: Int
    let previousStage: SanctuaryStage
    let palette: SanctuaryPalette

    var body: some View {
        let currentStage = SanctuaryStage.stage(forXP: totalXP)
        let stageEvolved = currentStage.rawValue > previousStage.rawValue
        let ratio = currentStage.progress(forXP: totalXP)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: currentStage.symbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
                Text(currentStage.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                if stageEvolved {
                    Text("Stage Evolved!")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.streakFlame)
                }
            }

            SanctuaryProgressBar(
                progress: ratio,
                tint: palette.primaryAccent,
                trackColor: palette.subtleFill,
                height: 6
            )

            HStack {
                Text(L("%lld XP", totalXP))
                    .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                Spacer()
                if let next = currentStage.nextStage {
                    Text(L("%lld XP to %@", max(0, next.minimumXP - totalXP), next.title))
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                } else {
                    Text("Max stage reached")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .padding(14)
        .background(palette.elevatedSurface, in: RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))
    }
}
