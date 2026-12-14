internal import SwiftUI

struct GuidedSessionCompletionCard: View {
    let plan: DailyPlan
    let completedPoseCount: Int
    let awardedMinutes: Int
    let streakDays: Int
    let onDone: () -> Void

    @State private var flareRotation: Double = 0
    @State private var pulseStreak = false

    var body: some View {
        ZStack {
            // Rotating ambient sunburst flare
            Image(systemName: "sun.max.fill")
                .font(.system(size: 140))
                .foregroundStyle(plan.gradient.first?.opacity(0.08) ?? Color.mint.opacity(0.08))
                .rotationEffect(.degrees(flareRotation))
                .blur(radius: 4)
                .onAppear {
                    withAnimation(.linear(duration: 15.0).repeatForever(autoreverses: false)) {
                        flareRotation = 360
                    }
                    withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                        pulseStreak = true
                    }
                }

            VStack(spacing: 28) {
                // Header badge
                ZStack {
                    Circle()
                        .fill(plan.gradient.first?.opacity(0.15) ?? Color.mint.opacity(0.15))
                        .frame(width: 100, height: 100)

                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 50, weight: .bold))
                        .foregroundStyle(LinearGradient(colors: plan.gradient, startPoint: .top, endPoint: .bottom))
                        .shadow(color: plan.gradient.first?.opacity(0.4) ?? .clear, radius: 10)
                }

                VStack(spacing: 6) {
                    Text("Practice Complete")
                        .font(.system(.title, design: .rounded).bold())
                        .foregroundStyle(.white)

                    Text("You've completed your flow. Well done!")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }

                // Statistics horizontal row — actual credited practice
                HStack(spacing: 12) {
                    StatBox(
                        title: "Poses Completed",
                        value: "\(completedPoseCount)",
                        icon: "figure.yoga",
                        tint: plan.gradient.first ?? .mint
                    )
                    StatBox(
                        title: "Time Spent",
                        value: "\(awardedMinutes) min",
                        icon: "clock.fill",
                        tint: plan.gradient.last ?? .teal
                    )
                }

                // Streak milestone badge
                if streakDays > 0 {
                    HStack(spacing: 8) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(.orange)
                        Text(L("%lld-Day Streak", streakDays))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.15), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.orange.opacity(0.35), lineWidth: 1.2))
                    .scaleEffect(pulseStreak ? 1.04 : 0.98)
                }

                // Done Button
                Button {
                    HapticsManager.shared.playLightImpact()
                    onDone()
                } label: {
                    Text("Complete Flow")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(colors: plan.gradient, startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: Capsule()
                        )
                        .shadow(color: plan.gradient.first?.opacity(0.3) ?? .clear, radius: 10, y: 4)
                }
                .buttonStyle(.tactile)
            }
            .padding(32)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 32))
            .overlay(
                RoundedRectangle(cornerRadius: 32)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1.2)
            )
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - Helper Stat Badge Box

private struct StatBox: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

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
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)

            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.45))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color.white.opacity(0.06), lineWidth: 1.0)
        )
    }
}

// MARK: - Guided Session HUD Subviews

struct GuidedPoseHeaderBar: View {
    let poseNumber: Int
    let totalPoses: Int
    let onClose: () -> Void
    let onOpenMixer: () -> Void

    var body: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Text(L("Pose %lld of %lld", poseNumber, totalPoses))
                .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            Spacer()
            Button(action: onOpenMixer) {
                Image(systemName: "slider.horizontal.3").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85)).frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .accessibilityLabel("Sound & Audio Mixer")
        }
    }
}

struct GuidedPoseInstructionCard: View {
    let text: String

    var body: some View {
        Text(text).font(.system(size: 14, weight: .medium)).multilineTextAlignment(.center)
            .foregroundStyle(.white.opacity(0.85)).lineSpacing(3).padding(18).frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.white.opacity(0.06), lineWidth: 1.0))
    }
}

struct GuidedPoseDialView: View {
    let pose: YogaPose
    let progress: Double
    let pulseOrb: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.04), lineWidth: 12).frame(width: 230, height: 230)
            Circle()
                .fill(LinearGradient(colors: pose.gradient, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.08))
                .frame(width: 220, height: 220).scaleEffect(pulseOrb ? 1.05 : 0.96).blur(radius: 5)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(LinearGradient(colors: pose.gradient, startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .frame(width: 230, height: 230).rotationEffect(.degrees(-90))
                .shadow(color: pose.gradient.first?.opacity(0.4) ?? .clear, radius: 8)
            Circle()
                .trim(from: 0, to: CGFloat(progress))
                .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 233, height: 233).rotationEffect(.degrees(-90)).blur(radius: 0.5)
            VStack(spacing: 10) {
                AnimatedPoseView(pose: pose, size: 76).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.5))
                    .shadow(color: pose.gradient.first?.opacity(0.35) ?? .clear, radius: 8).padding(.bottom, 2)
                Text(pose.name).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).padding(.horizontal, 20)
                Text(L("%lld / %lld sec", Int(progress * Double(pose.holdSeconds)), pose.holdSeconds))
                    .font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(width: 250, height: 250)
    }
}

struct GuidedSessionControlsView: View {
    let isPlaying: Bool
    let isLastPose: Bool
    let hasMultiplePoses: Bool
    let gradient: [Color]
    let onTogglePlay: () -> Void
    let onOpenCamera: () -> Void
    let onOpenCameraFlow: () -> Void
    let onAdvance: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onTogglePlay) {
                    Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1.0))
                }
                .buttonStyle(.tactile)

                Button(action: onOpenCamera) {
                    Label("AI Camera", systemImage: "camera.viewfinder")
                        .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.indigo)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Color.indigo.opacity(0.15), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.indigo.opacity(0.35), lineWidth: 1.0))
                }
                .buttonStyle(.tactile)
            }

            if hasMultiplePoses {
                Button(action: onOpenCameraFlow) {
                    Label("AI Camera Flow", systemImage: "sparkles.rectangle.stack")
                        .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.mint)
                        .frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(Color.mint.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.mint.opacity(0.32), lineWidth: 1.0))
                }
                .buttonStyle(.tactile)
            }

            Button(action: onAdvance) {
                Text(isLastPose ? "Finish Session" : "Next Pose")
                    .font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                    .shadow(color: gradient.first?.opacity(0.4) ?? .clear, radius: 10, y: 4)
            }
            .buttonStyle(.tactile)
        }
    }
}
