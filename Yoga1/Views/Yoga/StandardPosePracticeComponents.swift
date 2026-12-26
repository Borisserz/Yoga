internal import SwiftUI

// MARK: - Standard Pose Practice Subviews

struct StandardPoseHeaderBar: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let pose: YogaPose
    let onClose: () -> Void
    let onOpenMixer: () -> Void

    private var palette: SanctuaryPalette {
        themeManager.palette(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(palette.surface, in: Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel(L("Close"))

                Spacer()

                Text(pose.sanskrit)
                    .font(SanctuaryFont.serifSubtitle(14).italic())
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)

                Spacer()

                Button(action: onOpenMixer) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(palette.surface, in: Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(.tactile)
                .accessibilityLabel("Sound & Audio Mixer")
            }

            CircadianSwitchStatusRow()
        }
    }
}

struct StandardPoseStepCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let pose: YogaPose
    let stepIndex: Int
    let currentStep: String

    private var palette: SanctuaryPalette {
        themeManager.palette(for: colorScheme)
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "figure.mind.and.body")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                    Text(L("Step %lld of %lld", stepIndex + 1, max(1, pose.instructions.count)))
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                }
                Text(currentStep)
                    .font(SanctuaryFont.roundedBody(15))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(stepIndex)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .animation(reduceMotion ? nil : SanctuaryMotion.smooth, value: stepIndex)

            if pose.instructions.count > 1 {
                HStack(spacing: 6) {
                    ForEach(0..<pose.instructions.count, id: \.self) { i in
                        Capsule()
                            .fill(i == stepIndex ? palette.primaryAccent : palette.border)
                            .frame(width: i == stepIndex ? 18 : 7, height: 7)
                            .animation(reduceMotion ? nil : SanctuaryMotion.snappy, value: stepIndex)
                    }
                }
            }
        }
    }
}

struct StandardPoseDialView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool
    let elapsedSeconds: Int
    let holdSeconds: Int

    private var palette: SanctuaryPalette {
        themeManager.palette(for: colorScheme)
    }

    private var remainingSeconds: Int {
        max(0, holdSeconds - elapsedSeconds)
    }

    private var formattedRemaining: String {
        String(format: "%d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(palette.surface)
                    .frame(width: 232, height: 232)

                Circle()
                    .fill(palette.primaryAccent.opacity(palette.isDark ? 0.10 : 0.06))
                    .frame(width: 218, height: 218)
                    .scaleEffect(pulseOrb && !reduceMotion ? 1.02 : 0.98)

                AnimatedPoseView(pose: pose, size: 204)
                    .clipShape(Circle())

                Circle()
                    .stroke(palette.primaryAccent.opacity(palette.isDark ? 0.22 : 0.16), lineWidth: 11)
                    .frame(width: 232, height: 232)

                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(
                        palette.primaryAccent,
                        style: StrokeStyle(lineWidth: 11, lineCap: .round)
                    )
                    .frame(width: 232, height: 232)
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 244, height: 244)

            VStack(spacing: 4) {
                Text(formattedRemaining)
                    .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .linear(duration: 0.1), value: remainingSeconds)

                Text(pose.name)
                    .font(SanctuaryFont.serifTitle(20))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                    .padding(.horizontal, 16)
            }
        }
    }
}

struct StandardPoseCompletionView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let pose: YogaPose
    let elapsedSeconds: Int
    let onDone: () -> Void

    private var palette: SanctuaryPalette {
        themeManager.palette(for: colorScheme)
    }

    private var durationLabel: String {
        if elapsedSeconds >= 60 {
            let mins = max(1, Int((Double(elapsedSeconds) / 60.0).rounded()))
            return L("%lld min", mins)
        }
        return L("%lld sec practiced", max(1, elapsedSeconds))
    }

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    AnimatedPoseView(pose: pose, size: 84)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))

                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(palette.primaryAccent)
                        .background(palette.surface, in: Circle())
                }

                Text("Pose Complete")
                    .font(SanctuaryFont.serifDisplay(26))
                    .foregroundStyle(palette.textPrimary)

                Text(pose.name)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textSecondary)

                Text(durationLabel)
                    .font(SanctuaryFont.roundedMetric(13))
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(palette.primaryAccent.opacity(palette.isDark ? 0.18 : 0.12), in: Capsule())
            }

            Button(action: onDone) {
                Text("Done")
                    .font(SanctuaryFont.roundedTitle(16))
                    .foregroundStyle(palette.onPrimaryAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(26)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        .padding(.horizontal, 24)
    }
}
