internal import SwiftUI
internal import Charts

struct MinutesStatsDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var ringProgress: Double = 0

    /// `weeklyActivity` always returns 7 day slots — treat all-zero as empty for new users.
    private var hasWeeklyPractice: Bool {
        app.weeklyActivity.contains { $0.minutes > 0 }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    closeHeader(palette: palette)
                    heroRingSection(palette: palette)
                    weeklyDistributionCard(palette: palette)
                    metricsGrid(palette: palette)
                }
                .padding()
            }
        }
        .onAppear {
            let target = Double(app.completedMinutes) / 100.0
            if reduceMotion {
                ringProgress = target
            } else {
                withAnimation(.easeOut(duration: 1.5)) {
                    ringProgress = target
                }
            }
        }
    }

    private func closeHeader(palette: SanctuaryPalette) -> some View {
        HStack {
            Spacer()
            Button {
                HapticsManager.shared.playLightImpact()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(10)
                    .sanctuaryGlass(cornerRadius: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
        .padding(.bottom, 4)
    }

    private func heroRingSection(palette: SanctuaryPalette) -> some View {
        let clampedRing = min(1.0, max(0.0, ringProgress))

        return VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(palette.border, lineWidth: 2)
                    .frame(width: 170, height: 170)

                Circle()
                    .fill(palette.elevatedSurface)
                    .frame(width: 164, height: 164)
                    .shadow(color: .black.opacity(palette.isDark ? 0.45 : 0.10), radius: 8, y: 4)

                Circle()
                    .stroke(palette.border, lineWidth: 12)
                    .frame(width: 140, height: 140)

                Circle()
                    .trim(from: 0, to: CGFloat(clampedRing))
                    .stroke(
                        LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .frame(width: 140, height: 140)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10)

                VStack(spacing: 2) {
                    Text("\(app.completedMinutes)")
                        .font(SanctuaryFont.roundedMetric(38))
                        .foregroundStyle(palette.textPrimary)
                    Text("Minutes")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(width: 180, height: 180)

            Text("Total Practice Time")
                .font(SanctuaryFont.serifTitle(20))
                .foregroundStyle(palette.textPrimary)
                .padding(.top, 4)
        }
        .padding(.vertical, 8)
    }

    private func weeklyDistributionCard(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Weekly Distribution")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(palette.textPrimary)
                    Text("Minutes spent practicing each day")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Image(systemName: "chart.bar.xaxis")
                    .font(.title3)
                    .foregroundStyle(palette.primaryAccent)
            }

            if !hasWeeklyPractice {
                FeatureEmptyStateView(
                    systemImage: "chart.bar.xaxis",
                    title: "No sessions recorded this week yet.",
                    description: "Complete a practice to see your weekly distribution.",
                    accent: palette.primaryAccent,
                    compact: true
                )
                .frame(minHeight: 120)
            } else {
                Chart(Array(app.weeklyActivity.enumerated()), id: \.offset) { item in
                    BarMark(
                        x: .value("Day", item.element.label),
                        y: .value("Minutes", item.element.minutes)
                    )
                    .foregroundStyle(
                        LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .bottom, endPoint: .top)
                    )
                    .cornerRadius(6)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(palette.border)
                        AxisValueLabel()
                            .foregroundStyle(palette.textSecondary)
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(palette.border.opacity(0.6))
                        AxisValueLabel()
                            .foregroundStyle(palette.textPrimary)
                            .font(SanctuaryFont.roundedCaption(10))
                    }
                }
                .frame(height: 160)
                .padding(.vertical, 4)
                .accessibilityLabel("Weekly practice minutes chart")
            }
        }
        .padding(20)
        .sanctuaryGlass(cornerRadius: 28)
    }

    private func metricsGrid(palette: SanctuaryPalette) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
            MetricCard(
                title: "Sessions Done",
                value: "\(app.sessions.count)",
                subtitle: "Total sessions",
                systemImage: "figure.yoga",
                color: palette.primaryAccent,
                palette: palette
            )
            .card3DTilt()

            MetricCard(
                title: "Daily Goal",
                value: "\(app.sessionLengthMinutes) min",
                subtitle: "Target duration",
                systemImage: "target",
                color: .teal,
                palette: palette
            )
            .card3DTilt()

            MetricCard(
                title: "Avg Session",
                value: app.sessions.isEmpty ? "0 min" : "\(app.completedMinutes / app.sessions.count) min",
                subtitle: "Computed average",
                systemImage: "chart.bar.fill",
                color: .blue,
                palette: palette
            )
            .card3DTilt()

            MetricCard(
                title: "Target Days",
                value: "\(app.weeklyTargetDays)",
                subtitle: "Target days/week",
                systemImage: "calendar",
                color: palette.secondaryAccent,
                palette: palette
            )
            .card3DTilt()
        }
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let subtitle: String
    let systemImage: String
    let color: Color
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.16))
                        .frame(width: 34, height: 34)
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(color)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(value)
                    .font(SanctuaryFont.roundedMetric(20))
                    .foregroundStyle(palette.textPrimary)
                Text(title)
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(SanctuaryFont.roundedBody(10))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryGlass(cornerRadius: 22)
    }
}
