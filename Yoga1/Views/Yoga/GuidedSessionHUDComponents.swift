internal import SwiftUI

nonisolated enum GuidedPrepLogic: Sendable {
    static let defaultPrepSeconds = 5

    static func shouldEnterPrep(nextIndex: Int, totalPoses: Int) -> Bool {
        nextIndex > 0 && nextIndex < totalPoses
    }
}

enum GuidedCameraLaunch: Identifiable, Equatable {
    case singlePose(YogaPose)
    case flow(poses: [YogaPose], title: String)

    var id: String {
        switch self {
        case .singlePose(let pose): return "pose-\(pose.key)"
        case .flow(let poses, _): return "flow-\(poses.count)-\(poses.first?.key ?? "")"
        }
    }
}

// MARK: - Guided Session HUD Subviews

struct GuidedPoseHeaderBar: View {
    let poseNumber: Int
    let totalPoses: Int
    let onClose: () -> Void
    let onOpenMixer: () -> Void

    private let palette = SanctuaryPalette.night

    var body: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel(L("Close"))

            Spacer()

            Text(L("Pose %lld of %lld", poseNumber, totalPoses))
                .font(SanctuaryFont.roundedTitle(14))
                .foregroundStyle(palette.textPrimary)

            Spacer()

            Button(action: onOpenMixer) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: 44, height: 44)
                    .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                    .contentShape(Circle())
            }
            .buttonStyle(.tactile)
            .accessibilityLabel("Sound & Audio Mixer")
        }
    }
}

struct GuidedPoseProgressTrack: View {
    let poseNumber: Int
    let totalPoses: Int
    let gradient: [Color]

    private let palette = SanctuaryPalette.night

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(palette.border)
                Capsule()
                    .fill(LinearGradient(colors: gradient, startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * CGFloat(poseNumber) / CGFloat(max(1, totalPoses)))
                    .shadow(color: gradient.first?.opacity(0.4) ?? .clear, radius: 4)
            }
        }
        .frame(height: 6)
        .padding(.top, 4)
    }
}

struct GuidedPoseInstructionCard: View {
    let text: String

    private let palette = SanctuaryPalette.night

    var body: some View {
        Text(text)
            .font(SanctuaryFont.roundedBody(14))
            .multilineTextAlignment(.center)
            .foregroundStyle(palette.textPrimary.opacity(0.9))
            .lineSpacing(3)
            .padding(18)
            .frame(maxWidth: .infinity)
            .sanctuaryGlass(cornerRadius: 22, paletteOverride: .night)
    }
}

struct GuidedPoseDialView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool

    private let palette = SanctuaryPalette.night

    private var remainingSeconds: Int {
        let hold = max(1, pose.holdSeconds)
        let elapsed = Int(progress * Double(hold))
        return max(0, hold - elapsed)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(palette.border, lineWidth: 12)
                .frame(width: 230, height: 230)

            Circle()
                .fill(
                    LinearGradient(
                        colors: pose.gradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .opacity(0.12)
                )
                .frame(width: 220, height: 220)
                .scaleEffect(pulseOrb && !reduceMotion ? 1.05 : 0.96)
                .blur(radius: 5)

            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(
                    LinearGradient(colors: pose.gradient, startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .frame(width: 230, height: 230)
                .rotationEffect(.degrees(-90))
                .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 8)

            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(palette.textPrimary.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 233, height: 233)
                .rotationEffect(.degrees(-90))
                .blur(radius: 0.5)

            VStack(spacing: 8) {
                AnimatedPoseView(pose: pose, size: 76)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.5))
                    .shadow(color: pose.gradient.first?.opacity(0.35) ?? .clear, radius: 8)
                    .padding(.bottom, 2)

                Text(pose.name)
                    .font(SanctuaryFont.serifTitle(19))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                    .padding(.horizontal, 20)

                Text(L("%lld sec", remainingSeconds))
                    .font(SanctuaryFont.roundedMetric(20))
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .linear(duration: 0.1), value: remainingSeconds)
            }
        }
        .frame(width: 250, height: 250)
    }
}

struct GuidedPosePrepCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let secondsRemaining: Int
    let onSkipPrep: () -> Void

    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 18) {
            Text("Next Pose")
                .font(SanctuaryFont.roundedCaption(11))
                .tracking(1.4)
                .textCase(.uppercase)
                .foregroundStyle(palette.primaryAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(palette.primaryAccent.opacity(0.14), in: Capsule())

            Text(L("Get into %@", pose.name))
                .font(SanctuaryFont.serifTitle(22))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: pose.gradient.map { $0.opacity(0.18) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 132, height: 132)
                    .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.2))

                AnimatedPoseView(pose: pose, size: 112)
                    .clipShape(Circle())
            }

            Text("\(secondsRemaining)")
                .font(SanctuaryFont.roundedMetric(46))
                .foregroundStyle(palette.secondaryAccent)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: secondsRemaining)

            Button {
                HapticsManager.shared.playLightImpact()
                onSkipPrep()
            } label: {
                Text("Skip prep")
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .sanctuaryGlass(cornerRadius: 22, paletteOverride: .night)
            }
            .buttonStyle(.tactile)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .sanctuaryGlass(cornerRadius: 28, tint: palette.surface.opacity(0.84), paletteOverride: .night)
    }
}

struct GuidedSessionControlsView: View {
    let isPlaying: Bool
    let isLastPose: Bool
    let hasMultiplePoses: Bool
    let onTogglePlay: () -> Void
    let onOpenCamera: () -> Void
    let onOpenCameraFlow: () -> Void
    let onAdvance: () -> Void

    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onTogglePlay) {
                    Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .sanctuaryGlass(cornerRadius: 24, interactive: true, paletteOverride: .night)
                }
                .buttonStyle(.tactile)

                Button(action: onOpenCamera) {
                    Label("AI Camera", systemImage: "camera.viewfinder")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.secondaryAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .sanctuaryGlass(
                            cornerRadius: 24,
                            tint: palette.secondaryAccent.opacity(0.14),
                            paletteOverride: .night
                        )
                }
                .buttonStyle(.tactile)
            }

            if hasMultiplePoses {
                Button(action: onOpenCameraFlow) {
                    Label("AI Camera Flow", systemImage: "sparkles.rectangle.stack")
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(palette.primaryAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .sanctuaryGlass(
                            cornerRadius: 22,
                            tint: palette.primaryAccent.opacity(0.14),
                            paletteOverride: .night
                        )
                }
                .buttonStyle(.tactile)
            }

            Button(action: onAdvance) {
                Text(isLastPose ? "Finish Session" : "Next Pose")
                    .font(SanctuaryFont.roundedTitle(16))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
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
    }
}

struct GuidedBreathCooldownPhaseView: View {
    let pattern: BreathPattern
    let phaseLabel: String
    let phaseRemaining: Double?
    let scale: CGFloat
    let currentRound: Int
    let totalRounds: Int
    let isPlaying: Bool
    let onClose: () -> Void
    let onOpenMixer: () -> Void
    let onTogglePlay: () -> Void
    let onFinish: () -> Void

    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(L("Close"))

                Spacer()

                Text(L("Round %lld of %lld", currentRound, totalRounds))
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                Button(action: onOpenMixer) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, interactive: true, paletteOverride: .night)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel("Sound & Audio Mixer")
            }

            GuidedPoseProgressTrack(
                poseNumber: currentRound,
                totalPoses: totalRounds,
                gradient: [pattern.color, palette.primaryAccent]
            )

            VStack(spacing: 6) {
                Text(pattern.title)
                    .font(SanctuaryFont.serifTitle(24))
                    .foregroundStyle(palette.textPrimary)
                Text("Closing breathwork")
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 0)

            BreathSphereView(
                selected: pattern,
                phase: phaseLabel,
                phaseRemaining: phaseRemaining,
                isPaused: !isPlaying,
                scale: scale,
                palette: palette
            )

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                Button(action: onTogglePlay) {
                    Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.textPrimary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .sanctuaryGlass(cornerRadius: 24, interactive: true, paletteOverride: .night)
                }
                .buttonStyle(.tactile)

                Button(action: onFinish) {
                    Text("Finish Session")
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            LinearGradient(
                                colors: [palette.primaryAccent, palette.secondaryAccent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Capsule()
                        )
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }
}

struct GuidedSessionEmptyStateView: View {
    let onClose: () -> Void
    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(palette.primaryAccent.opacity(0.16))
                    .frame(width: 72, height: 72)
                Image(systemName: "figure.yoga")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(palette.primaryAccent)
            }

            VStack(spacing: 6) {
                Text("No poses in this flow")
                    .font(SanctuaryFont.serifTitle(22))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                Text("This practice has no poses available right now.")
                    .font(SanctuaryFont.roundedBody(14))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                HapticsManager.shared.playLightImpact()
                onClose()
            } label: {
                Text("Close")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(28)
        .sanctuaryGlass(cornerRadius: 28, paletteOverride: .night)
        .padding(.horizontal, 24)
    }
}
