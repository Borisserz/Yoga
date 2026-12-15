internal import SwiftUI

struct GuidedSessionCompletionCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let plan: DailyPlan
    let completedPoseCount: Int
    let awardedMinutes: Int
    let streakDays: Int
    let earnedXP: Int
    let totalXP: Int
    let previousStage: SanctuaryStage
    let onDone: () -> Void

    @State private var flareRotation: Double = 0
    @State private var pulseStreak = false

    private let palette = SanctuaryPalette.night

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
        ZStack {
            SanctuaryParticleCanvas(isDarkOverride: true)
                .ignoresSafeArea()

            Image(systemName: "sun.max.fill")
                .font(.system(size: 140))
                .foregroundStyle((plan.gradient.first ?? palette.primaryAccent).opacity(0.08))
                .rotationEffect(.degrees(reduceMotion ? 0 : flareRotation))
                .blur(radius: 4)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.linear(duration: 15.0).repeatForever(autoreverses: false)) {
                        flareRotation = 360
                    }
                    withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                        pulseStreak = true
                    }
                }

            VStack(spacing: 22) {
                headerBadge
                titleSection

                HStack(spacing: 12) {
                    StatBox(
                        title: "Poses Completed",
                        value: "\(completedPoseCount)",
                        icon: "figure.yoga",
                        tint: palette.primaryAccent
                    )
                    StatBox(
                        title: "Time Spent",
                        value: L("%lld min", awardedMinutes),
                        icon: "clock.fill",
                        tint: palette.secondaryAccent
                    )
                }

                if earnedXP > 0 {
                    xpPill
                }

                SanctuaryCompletionEvolutionBar(
                    totalXP: totalXP,
                    previousStage: previousStage,
                    palette: palette
                )

                if streakDays > 0 {
                    streakBadge
                }

                Button {
                    HapticsManager.shared.playLightImpact()
                    onDone()
                } label: {
                    Text("Complete Flow")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(
                                colors: [palette.primaryAccent, palette.secondaryAccent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Capsule()
                        )
                        .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
                }
                .buttonStyle(.tactile)
            }
            .padding(28)
            .sanctuaryGlass(cornerRadius: 32, paletteOverride: .night)
            .padding(.horizontal, 24)
        }
    }

    private var headerBadge: some View {
        ZStack {
            Circle()
                .fill(palette.primaryAccent.opacity(0.16))
                .frame(width: 92, height: 92)

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [palette.primaryAccent, palette.secondaryAccent],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: palette.primaryAccent.opacity(0.4), radius: 10)
        }
    }

    private var titleSection: some View {
        VStack(spacing: 6) {
            Text("Practice Complete")
                .font(SanctuaryFont.serifDisplay(28))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)

            Text("You've completed your flow. Well done!")
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var xpPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .bold))
            Text(L("+%lld XP", earnedXP))
                .font(SanctuaryFont.roundedMetric(14))
                .contentTransition(reduceMotion ? .identity : .numericText())
        }
        .foregroundStyle(palette.secondaryAccent)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(palette.secondaryAccent.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(palette.secondaryAccent.opacity(0.35), lineWidth: 1))
    }

    private var streakBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: "flame.fill")
                .foregroundStyle(palette.secondaryAccent)
            Text(L("%lld-Day Streak", streakDays))
                .font(SanctuaryFont.roundedTitle(15))
                .foregroundStyle(palette.textPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(palette.secondaryAccent.opacity(0.15), in: Capsule())
        .overlay(Capsule().strokeBorder(palette.secondaryAccent.opacity(0.35), lineWidth: 1.2))
        .scaleEffect(pulseStreak && !reduceMotion ? 1.04 : 0.98)
    }
}

// MARK: - Helper Subviews

private struct SanctuaryCompletionEvolutionBar: View {
    let totalXP: Int
    let previousStage: SanctuaryStage
    let palette: SanctuaryPalette

    var body: some View {
        let currentStage = SanctuaryStage.stage(forXP: totalXP)
        let stageEvolved = currentStage.rawValue > previousStage.rawValue
        let ratio = currentStage.progress(forXP: totalXP)
        let barGradient = LinearGradient(
            colors: [palette.primaryAccent, palette.secondaryAccent],
            startPoint: .leading,
            endPoint: .trailing
        )

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: currentStage.symbolName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.primaryAccent)

                Text(currentStage.title)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)

                Spacer()

                if stageEvolved {
                    Text("Stage Evolved!")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.secondaryAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(palette.secondaryAccent.opacity(0.18), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.secondaryAccent.opacity(0.45), lineWidth: 1))
                        .shadow(color: palette.secondaryAccent.opacity(0.35), radius: 6)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border)
                    Capsule()
                        .fill(barGradient)
                        .frame(width: max(8, geo.size.width * ratio))
                }
            }
            .frame(height: 7)

            HStack {
                Text(L("%lld XP", totalXP))
                    .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                Spacer()
                if let next = currentStage.nextStage {
                    Text(L("%lld XP to %@", max(0, next.minimumXP - totalXP), next.title))
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                } else {
                    Text("Max stage reached")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.secondaryAccent)
                }
            }
        }
        .padding(14)
        .sanctuaryGlass(cornerRadius: 20, tint: palette.surface.opacity(0.45), paletteOverride: .night)
    }
}

private struct StatBox: View {
    let title: LocalizedStringKey
    let value: String
    let icon: String
    let tint: Color

    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.15))
                    .frame(width: 38, height: 38)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(tint)
            }

            Text(value)
                .font(SanctuaryFont.roundedMetric(18))
                .foregroundStyle(palette.textPrimary)

            Text(title)
                .font(SanctuaryFont.roundedCaption(10))
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .sanctuaryGlass(cornerRadius: 20, tint: palette.surface.opacity(0.45), paletteOverride: .night)
    }
}
