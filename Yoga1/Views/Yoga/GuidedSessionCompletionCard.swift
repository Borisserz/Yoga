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
    @State private var displayedXP = 0
    @State private var burstStart: Date?
    @State private var showingReceiptShare = false

    private let palette = SanctuaryPalette.night

    private var stageEvolved: Bool {
        SanctuaryStage.stage(forXP: totalXP).rawValue > previousStage.rawValue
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
        ZStack {
            SanctuaryParticleCanvas(isDarkOverride: true)
                .ignoresSafeArea()

            Image(systemName: "sun.max.fill")
                .font(.system(size: 140))
                .foregroundStyle((plan.gradient.first ?? palette.primaryAccent).opacity(0.08))
                .rotationEffect(.degrees(reduceMotion ? 0 : flareRotation))
                .blur(radius: 4)
                .onAppear {
                    if reduceMotion {
                        displayedXP = earnedXP
                        return
                    }
                    withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.18)) {
                        displayedXP = earnedXP
                    }
                    withAnimation(.linear(duration: 15.0).repeatForever(autoreverses: false)) {
                        flareRotation = 360
                    }
                    withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                        pulseStreak = true
                    }
                    if stageEvolved {
                        burstStart = Date()
                    }
                }

            if stageEvolved, !reduceMotion, let burstStart {
                StageEvolutionPetalBurstView(startDate: burstStart, palette: palette)
                    .allowsHitTesting(false)
            }

            ScrollView(showsIndicators: false) {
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
                    .shadow(color: stageEvolved ? palette.accentGold.opacity(0.30) : .clear, radius: 14, y: 4)

                    if streakDays > 0 {
                        streakBadge
                    }

                    Button {
                        HapticsManager.shared.playLightImpact()
                        showingReceiptShare = true
                    } label: {
                        Label("Share Receipt", systemImage: "square.and.arrow.up")
                            .font(SanctuaryFont.roundedTitle(14))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.primaryAccent.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.tactile)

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
                .padding(.vertical, 20)
            }
            .scrollBounceBehavior(.basedOnSize)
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
            Text(L("+%lld XP", displayedXP))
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
                    .minimumScaleFactor(0.72)

                Spacer()

                if stageEvolved {
                    Text("Stage Evolved!")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.secondaryAccent)
                        .lineLimit(1)
                        .fixedSize()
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
                        .minimumScaleFactor(0.72)
                } else {
                    Text("Max stage reached")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.secondaryAccent)
                        .lineLimit(1)
                        .fixedSize()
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

private struct StageEvolutionPetalBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var burstFinished = false

    let startDate: Date
    let palette: SanctuaryPalette

    private let duration: TimeInterval = 2.4

    var body: some View {
        Group {
            if !reduceMotion && !burstFinished {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: scenePhase != .active)) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(startDate)
                    let progress = min(1.0, max(0.0, elapsed / duration))

                    Canvas { context, size in
                        guard progress < 1.0 else { return }
                        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.34)
                        let fade = 1.0 - progress * progress

                        for i in 0..<24 {
                            let seed = Double(i)
                            let angle = (seed / 24.0) * .pi * 2.0 + sin(seed * 1.7) * 0.25
                            let distance = (38.0 + (seed.truncatingRemainder(dividingBy: 5.0)) * 28.0) * (0.25 + progress * 1.25)
                            let gravity = progress * progress * 64.0
                            let x = center.x + cos(angle) * distance
                            let y = center.y + sin(angle) * distance + gravity
                            let r = (3.0 + seed.truncatingRemainder(dividingBy: 3.0)) * (1.0 - progress * 0.35)
                            let rect = CGRect(x: x - r, y: y - r * 1.35, width: r * 2, height: r * 2.7)
                            let color = i.isMultiple(of: 2) ? palette.accentGold : palette.primaryAccent
                            context.opacity = fade * 0.85
                            context.fill(Ellipse().path(in: rect), with: .color(color))
                        }
                    }
                    .ignoresSafeArea()
                }
                .task {
                    try? await Task.sleep(for: .seconds(duration))
                    burstFinished = true
                }
            }
        }
        .allowsHitTesting(false)
    }
}
