internal import SwiftUI

struct ProfileStatsGridView: View {
    let app: AppState
    let onTapMinutes: () -> Void
    let onTapAI: () -> Void
    let onTapStreak: () -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            // Level Stat Card
            VStack(alignment: .leading, spacing: 8) {
                Text("Level Progress")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
                HStack(spacing: 8) {
                    LevelRing(level: app.level, progress: app.levelProgress)
                        .frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("Lvl %lld", app.level))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(L("xp.total", app.totalXP))
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.4))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.03))
            .cornerRadius(18)
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))

            // Total Practice Minutes Card
            Button {
                HapticsManager.shared.playLightImpact()
                onTapMinutes()
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Total Practice")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color.indigo.opacity(0.12))
                                .frame(width: 36, height: 36)
                            Image(systemName: "clock.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(.indigo)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L("%lld min", app.completedMinutes))
                                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("Time in flow")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.4))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.03))
                .cornerRadius(18)
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Last AI Score Card
            Button {
                HapticsManager.shared.playLightImpact()
                onTapAI()
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Last AI Accuracy")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color.mint.opacity(0.12))
                                .frame(width: 36, height: 36)
                            Image(systemName: "camera.viewfinder")
                                .font(.system(size: 16))
                                .foregroundStyle(.mint)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            if app.lastSessionScore > 0 {
                                Text(L("score.percent", app.lastSessionScore))
                                    .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.mint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            } else {
                                Text("—")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.3))
                            }
                            Text("Technique score")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.4))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.03))
                .cornerRadius(18)
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Daily Streaks Card
            Button {
                HapticsManager.shared.playLightImpact()
                onTapStreak()
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Consistency")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5))
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color.orange.opacity(0.12))
                                .frame(width: 36, height: 36)
                            Image(systemName: "flame.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(.orange)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L("%lld days", app.streakDays))
                                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("Current streak")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.4))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.03))
                .cornerRadius(18)
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .card3DTilt(maxTilt: 6.0, cornerRadius: 18.0)
    }
}
