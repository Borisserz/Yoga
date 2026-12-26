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

// MARK: - Guided Session HUD Subviews (Circadian Adaptive: Bright Studio by Day, OLED Dark at Night)

struct GuidedPoseHeaderBar: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let poseNumber: Int
    let totalPoses: Int
    let onClose: () -> Void
    let onOpenMixer: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 10) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(L("Close"))

                Spacer()

                Text(L("Pose %lld of %lld", poseNumber, totalPoses))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                Button(action: onOpenMixer) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel("Sound & Audio Mixer")
            }

            CircadianSwitchStatusRow()
        }
    }
}

struct GuidedPoseProgressTrack: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let poseNumber: Int
    let totalPoses: Int
    let gradient: [Color]

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        SanctuaryProgressBar(
            progress: Double(poseNumber) / Double(max(1, totalPoses)),
            tint: palette.primaryAccent,
            trackColor: palette.subtleFill,
            height: 5
        )
        .padding(.top, 4)
    }
}

struct GuidedPoseInstructionCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let text: String

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        Text(text)
            .font(.body)
            .multilineTextAlignment(.center)
            .foregroundStyle(palette.textPrimary.opacity(0.9))
            .lineSpacing(3)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
    }
}

struct GuidedPoseDialView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool

    private var remainingSeconds: Int {
        let hold = max(1, pose.holdSeconds)
        let elapsed = Int(progress * Double(hold))
        return max(0, hold - elapsed)
    }

    private var formattedRemaining: String {
        String(format: "%d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(palette.surface)
                    .frame(width: 224, height: 224)

                AnimatedPoseView(pose: pose, size: 196)
                    .clipShape(Circle())

                Circle()
                    .stroke(palette.primaryAccent.opacity(palette.isDark ? 0.22 : 0.16), lineWidth: 10)
                    .frame(width: 224, height: 224)

                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(palette.primaryAccent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 224, height: 224)
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 236, height: 236)

            VStack(spacing: 4) {
                Text(formattedRemaining)
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .linear(duration: 0.1), value: remainingSeconds)

                Text(pose.name)
                    .font(.title3.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .padding(.horizontal, 16)
            }
        }
    }
}

struct GuidedPosePrepCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let secondsRemaining: Int
    let onSkipPrep: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 18) {
            Text("Next Pose")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.primaryAccent)

            Text(L("Get into %@", pose.name))
                .font(.title2.bold())
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            AnimatedPoseView(pose: pose, size: 120)

            Text("\(secondsRemaining)")
                .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.primaryAccent)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: secondsRemaining)

            Button {
                HapticsManager.shared.playLightImpact()
                onSkipPrep()
            } label: {
                Text("Skip prep")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 44)
                    .background(palette.subtleFill, in: Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }
}

struct GuidedSessionControlsView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let isPlaying: Bool
    let isLastPose: Bool
    let hasMultiplePoses: Bool
    let onTogglePlay: () -> Void
    let onOpenCamera: () -> Void
    let onOpenCameraFlow: () -> Void
    let onAdvance: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: onTogglePlay) {
                    Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(palette.surface, in: Capsule())
                }
                .buttonStyle(.tactile)

                Button(action: onOpenCamera) {
                    Label("AI Camera", systemImage: "camera.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.primaryAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(palette.accentSurface, in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            if hasMultiplePoses {
                Button(action: onOpenCameraFlow) {
                    Label("AI Camera Flow", systemImage: "sparkles.rectangle.stack")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(palette.surface, in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            Button(action: onAdvance) {
                Text(isLastPose ? "Finish Session" : "Next Pose")
                    .font(.headline)
                    .foregroundStyle(palette.onPrimaryAccent)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)
        }
    }
}

struct GuidedBreathCooldownPhaseView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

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

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 22) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(L("Close"))

                Spacer()

                Text(L("Round %lld of %lld", currentRound, totalRounds))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                Button(action: onOpenMixer) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .sanctuaryGlass(cornerRadius: 22, interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel("Sound & Audio Mixer")
            }

            GuidedPoseProgressTrack(
                poseNumber: currentRound,
                totalPoses: totalRounds,
                gradient: [palette.breathTeal, palette.primaryAccent]
            )

            VStack(spacing: 4) {
                Text(pattern.title)
                    .font(.title2.bold())
                    .foregroundStyle(palette.textPrimary)
                Text("Closing breathwork")
                    .font(.subheadline)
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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(palette.surface, in: Capsule())
                }
                .buttonStyle(.tactile)

                Button(action: onFinish) {
                    Text("Finish Session")
                        .font(.headline)
                        .foregroundStyle(palette.onPrimaryAccent)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }
}

struct GuidedSessionEmptyStateView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let onClose: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 18) {
            Image(systemName: "figure.yoga")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(palette.primaryAccent)
                .frame(width: 64, height: 64)
                .background(palette.accentSurface, in: Circle())

            VStack(spacing: 6) {
                Text("No poses in this flow")
                    .font(.title3.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                Text("This practice has no poses available right now.")
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                HapticsManager.shared.playLightImpact()
                onClose()
            } label: {
                Text("Close")
                    .font(.headline)
                    .foregroundStyle(palette.onPrimaryAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(24)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
        .padding(.horizontal, 24)
    }
}
