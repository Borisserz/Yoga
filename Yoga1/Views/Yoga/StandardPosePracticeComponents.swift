internal import SwiftUI

// MARK: - Standard Pose Practice Subviews

struct StandardPoseHeaderBar: View {
    let pose: YogaPose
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

            VStack(alignment: .trailing, spacing: 2) {
                Text("STANDARD PRACTICE")
                    .font(SanctuaryFont.roundedCaption(10))
                    .tracking(1.6)
                    .foregroundStyle(palette.primaryAccent)
                Text(pose.sanskrit)
                    .font(SanctuaryFont.serifSubtitle(13).italic())
                    .foregroundStyle(palette.textSecondary)
            }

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
            .padding(.leading, 8)
        }
    }
}

struct StandardPoseStepCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pose: YogaPose
    let stepIndex: Int
    let currentStep: String

    private let palette = SanctuaryPalette.night

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .bold))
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
            .sanctuaryGlass(cornerRadius: 22, paletteOverride: .night)
            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85), value: stepIndex)

            if pose.instructions.count > 1 {
                HStack(spacing: 6) {
                    ForEach(0..<pose.instructions.count, id: \.self) { i in
                        Capsule()
                            .fill(
                                i == stepIndex
                                    ? AnyShapeStyle(LinearGradient(colors: pose.gradient, startPoint: .leading, endPoint: .trailing))
                                    : AnyShapeStyle(palette.border)
                            )
                            .frame(width: i == stepIndex ? 18 : 7, height: 7)
                            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: stepIndex)
                    }
                }
            }
        }
    }
}

struct StandardPoseDialView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool
    let elapsedSeconds: Int
    let holdSeconds: Int

    private let palette = SanctuaryPalette.night

    private var remainingSeconds: Int {
        max(0, holdSeconds - elapsedSeconds)
    }

    var body: some View {
        ZStack {
            Circle().stroke(palette.border, lineWidth: 14).frame(width: 250, height: 250)
            Circle()
                .fill(LinearGradient(colors: pose.gradient.map { $0.opacity(0.14) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 236, height: 236)
                .scaleEffect(pulseOrb && !reduceMotion ? 1.05 : 0.96)
                .blur(radius: 4)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(
                    LinearGradient(colors: pose.gradient, startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .frame(width: 250, height: 250)
                .rotationEffect(.degrees(-90))
                .shadow(color: pose.gradient.first?.opacity(0.45) ?? .clear, radius: 10)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(palette.textPrimary.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 254, height: 254)
                .rotationEffect(.degrees(-90))
                .blur(radius: 0.5)
            VStack(spacing: 8) {
                AnimatedPoseView(pose: pose, size: 88)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.5))
                    .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 10)
                Text(pose.name)
                    .font(SanctuaryFont.serifTitle(19))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                    .padding(.horizontal, 16)
                Text(L("%lld sec", remainingSeconds))
                    .font(SanctuaryFont.roundedMetric(22))
                    .foregroundStyle(palette.primaryAccent)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .linear(duration: 0.1), value: remainingSeconds)
            }
        }
        .frame(width: 270, height: 270)
    }
}

struct StandardPoseCompletionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pose: YogaPose
    let elapsedSeconds: Int
    let onDone: () -> Void

    @State private var flareRotation: Double = 0

    private let palette = SanctuaryPalette.night

    private var durationLabel: String {
        if elapsedSeconds >= 60 {
            let mins = max(1, Int((Double(elapsedSeconds) / 60.0).rounded()))
            return L("%lld min", mins)
        }
        return L("%lld sec practiced", max(1, elapsedSeconds))
    }

    var body: some View {
        ZStack {
            SanctuaryParticleCanvas(isDarkOverride: true)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 120))
                        .foregroundStyle((pose.gradient.first ?? palette.primaryAccent).opacity(0.12))
                        .rotationEffect(.degrees(reduceMotion ? 0 : flareRotation))
                        .blur(radius: 2)
                    VStack(spacing: 14) {
                        AnimatedPoseView(pose: pose, size: 78)
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.5))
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
                            .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                    }
                }

                Button(action: onDone) {
                    Text("Done")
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
                }
                .buttonStyle(.tactile)
            }
            .padding(28)
            .sanctuaryGlass(cornerRadius: 32, paletteOverride: .night)
            .padding(.horizontal, 24)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) { flareRotation = 360 }
        }
    }
}
