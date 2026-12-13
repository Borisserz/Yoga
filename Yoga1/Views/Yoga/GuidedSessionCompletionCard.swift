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
