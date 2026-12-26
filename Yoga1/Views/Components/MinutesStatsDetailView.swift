internal import SwiftUI
internal import Charts

struct MinutesStatsDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum StatsPeriod: String, CaseIterable {
        case sevenDays = "7D"
        case thirtyDays = "30D"

        var localizedTitle: String {
            switch self {
            case .sevenDays: L("stats.period.7d")
            case .thirtyDays: L("stats.period.30d")
            }
        }
    }

    struct ChartSlot: Identifiable {
        let id: String
        let tooltipLabel: String
        let axisLabel: String
        let minutes: Int
    }

    @State private var ringProgress: Double = 0
    @State private var selectedPeriod: StatsPeriod = .sevenDays
    @State private var selectedSlotID: String?
    @State private var isChartAnimated = false

    nonisolated static func nextMilestone(for completedMinutes: Int) -> Int {
        let safe = max(0, completedMinutes)
        let milestones = [60, 150, 300, 600, 1000, 2000, 5000]
        if let next = milestones.first(where: { safe < $0 }) {
            return next
        }
        return ((safe / 1000) + 1) * 1000
    }

    private static let cachedDayNumberFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter
    }()

    private var periodSlots: [ChartSlot] {
        switch selectedPeriod {
        case .sevenDays:
            return app.weeklyActivity.map {
                ChartSlot(id: $0.label, tooltipLabel: $0.label, axisLabel: $0.label, minutes: $0.minutes)
            }
        case .thirtyDays:
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            var minutesByDay: [Date: Int] = [:]
            for session in app.sessions {
                let day = calendar.startOfDay(for: session.date)
                minutesByDay[day, default: 0] += session.durationMinutes
            }
            return (-29...0).map { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: today) ?? today
                let dayNumber = Self.cachedDayNumberFormatter.string(from: date)
                let shortDate = date.formatted(date: .abbreviated, time: .omitted)
                let id = String(offset + 29)
                return ChartSlot(id: id, tooltipLabel: shortDate, axisLabel: dayNumber, minutes: minutesByDay[date] ?? 0)
            }
        }
    }

    private var selectedSlot: ChartSlot? {
        guard let selectedSlotID else { return nil }
        return periodSlots.first { $0.id == selectedSlotID }
    }

    private var hasPeriodPractice: Bool {
        periodSlots.contains { $0.minutes > 0 }
    }

    private var thirtyDayAxisTickIDs: [String] {
        let slots = periodSlots
        let indices = [0, 7, 14, 21, slots.count - 1].filter { $0 >= 0 && $0 < slots.count }
        return indices.map { slots[$0].id }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    heroRingSection(palette: palette)
                    weeklyDistributionCard(palette: palette)
                    metricsGrid(palette: palette)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Total Practice Time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    }
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.primaryAccent)
                }
            }
        }
        .onAppear {
            let milestone = Self.nextMilestone(for: app.completedMinutes)
            let target = Double(app.completedMinutes) / Double(max(1, milestone))
            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                ringProgress = target
            }
        }
    }

    private func heroRingSection(palette: SanctuaryPalette) -> some View {
        let clampedRing = min(1.0, max(0.0, ringProgress))

        return VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(palette.subtleFill, lineWidth: 12)
                    .frame(width: 148, height: 148)

                Circle()
                    .trim(from: 0, to: CGFloat(clampedRing))
                    .stroke(
                        palette.primaryAccent,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .frame(width: 148, height: 148)
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 2) {
                    Text("\(app.completedMinutes)")
                        .font(SanctuaryFont.roundedMetric(38))
                        .foregroundStyle(palette.textPrimary)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: app.completedMinutes)
                    Text("Minutes")
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(width: 164, height: 164)

            Text(L("%lld / %lld min", app.completedMinutes, Self.nextMilestone(for: app.completedMinutes)))
                .font(SanctuaryFont.roundedCaption(13).monospacedDigit())
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func weeklyDistributionCard(palette: SanctuaryPalette) -> some View {
        let slots = periodSlots
        let periodMinutes = slots.reduce(0) { $0 + $1.minutes }
        let periodSubtitle = selectedPeriod == .sevenDays
            ? L("stats.distribution.7d_subtitle", periodMinutes)
            : L("stats.distribution.30d_subtitle", periodMinutes)

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedPeriod == .sevenDays ? "Weekly Distribution" : "Monthly Distribution")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(palette.textPrimary)
                    HStack(spacing: 6) {
                        Text(periodSubtitle)
                            .font(SanctuaryFont.roundedBody(12))
                            .foregroundStyle(palette.textSecondary)
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: periodMinutes)
                        if app.sessionLengthMinutes > 0 {
                            Text("·")
                                .foregroundStyle(palette.textTertiary)
                            Text(L("Goal: %lld min", app.sessionLengthMinutes))
                                .font(SanctuaryFont.roundedCaption(12))
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
                Spacer(minLength: 8)
            }

            Picker("Period", selection: $selectedPeriod) {
                ForEach(StatsPeriod.allCases, id: \.self) { period in
                    Text(period.localizedTitle).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: selectedPeriod) { _, _ in
                selectedSlotID = nil
                HapticsManager.shared.playSelection()
            }

            if !hasPeriodPractice {
                FeatureEmptyStateView(
                    systemImage: "chart.bar.xaxis",
                    title: selectedPeriod == .sevenDays ? "No sessions recorded this week yet." : "No sessions recorded this month yet.",
                    description: "Complete a practice to see your distribution.",
                    accent: palette.primaryAccent,
                    compact: true
                )
                .frame(minHeight: 120)
            } else {
                MinutesDistributionChart(
                    slots: slots,
                    dailyGoalMinutes: app.sessionLengthMinutes,
                    isThirtyDays: selectedPeriod == .thirtyDays,
                    thirtyDayAxisTickIDs: thirtyDayAxisTickIDs,
                    selectedSlotID: $selectedSlotID,
                    selectedSlot: selectedSlot,
                    isChartAnimated: $isChartAnimated,
                    palette: palette,
                    reduceMotion: reduceMotion
                )
                .animation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion), value: selectedPeriod)
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func metricsGrid(palette: SanctuaryPalette) -> some View {
        let avgMinutes = app.sessions.isEmpty
            ? 0
            : Int((Double(app.completedMinutes) / Double(app.sessions.count)).rounded())

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            MetricCard(
                title: "Sessions Done",
                valueText: "\(app.sessions.count)",
                subtitle: "Total sessions",
                systemImage: "figure.yoga",
                color: palette.primaryAccent,
                palette: palette
            )

            MetricCard(
                title: "Daily Goal",
                valueText: L("%lld min", app.sessionLengthMinutes),
                subtitle: "Target duration",
                systemImage: "target",
                color: palette.accentGold,
                palette: palette
            )

            MetricCard(
                title: "Avg Session",
                valueText: L("%lld min", avgMinutes),
                subtitle: "Computed average",
                systemImage: "chart.bar.fill",
                color: palette.calmIndigo,
                palette: palette
            )

            MetricCard(
                title: "Target Days",
                valueText: "\(app.weeklyTargetDays)",
                subtitle: "Target days/week",
                systemImage: "calendar",
                color: palette.breathTeal,
                palette: palette
            )
        }
    }
}

private struct MinutesDistributionChart: View {
    let slots: [MinutesStatsDetailView.ChartSlot]
    let dailyGoalMinutes: Int
    let isThirtyDays: Bool
    let thirtyDayAxisTickIDs: [String]
    @Binding var selectedSlotID: String?
    let selectedSlot: MinutesStatsDetailView.ChartSlot?
    @Binding var isChartAnimated: Bool
    let palette: SanctuaryPalette
    let reduceMotion: Bool

    var body: some View {
        let maxMinutes = max(dailyGoalMinutes, slots.map(\.minutes).max() ?? 0, 10)
        let yUpperBound = Double(maxMinutes) + max(4.0, Double(maxMinutes) * 0.18)

        Chart {
            ForEach(slots) { slot in
                let isHighlighted = selectedSlotID == nil || selectedSlotID == slot.id
                BarMark(
                    x: .value("Day", slot.id),
                    y: .value("Minutes", isChartAnimated ? Double(slot.minutes) : 0.0)
                )
                .foregroundStyle(palette.primaryAccent)
                .opacity(isHighlighted ? 1.0 : 0.32)
                .cornerRadius(isThirtyDays ? 3 : 5)
            }

            if dailyGoalMinutes > 0 {
                RuleMark(y: .value("Daily Goal", dailyGoalMinutes))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(palette.textTertiary)
            }

            if let slot = selectedSlot {
                RuleMark(x: .value("Day", slot.id))
                    .foregroundStyle(palette.primaryAccent.opacity(0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .annotation(
                        position: .top,
                        alignment: .center,
                        spacing: 6,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        Text("\(slot.tooltipLabel) · \(L("%lld min", slot.minutes))")
                            .font(SanctuaryFont.roundedCaption(11))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(palette.elevatedSurface, in: Capsule())
                    }
            }
        }
        .chartYScale(domain: 0...yUpperBound)
        .chartXSelection(value: $selectedSlotID)
        .onChange(of: selectedSlotID) { oldValue, newValue in
            if newValue != nil, newValue != oldValue {
                HapticsManager.shared.playSelection()
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.75, dash: [4, 4]))
                    .foregroundStyle(palette.border)
                AxisValueLabel()
                    .foregroundStyle(palette.textSecondary)
                    .font(.caption2.monospacedDigit())
            }
        }
        .chartXAxis {
            if !isThirtyDays {
                AxisMarks { value in
                    AxisValueLabel {
                        if let id = value.as(String.self),
                           let slot = slots.first(where: { $0.id == id }) {
                            Text(slot.axisLabel)
                                .foregroundStyle(palette.textSecondary)
                                .font(SanctuaryFont.roundedCaption(11))
                        }
                    }
                }
            } else {
                AxisMarks(values: thirtyDayAxisTickIDs) { value in
                    AxisValueLabel {
                        if let id = value.as(String.self),
                           let slot = slots.first(where: { $0.id == id }) {
                            Text(slot.axisLabel)
                                .foregroundStyle(palette.textSecondary)
                                .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                        }
                    }
                }
            }
        }
        .frame(height: 170)
        .padding(.vertical, 4)
        .accessibilityLabel(isThirtyDays ? "Monthly practice minutes chart" : "Weekly practice minutes chart")
        .onAppear {
            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                isChartAnimated = true
            }
        }
    }
}

private struct MetricCard: View {
    let title: LocalizedStringKey
    let valueText: String
    let subtitle: LocalizedStringKey
    let systemImage: String
    let color: Color
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: valueText)
                    .font(SanctuaryFont.roundedMetric(22))
                    .foregroundStyle(palette.textPrimary)
                Text(title)
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(SanctuaryFont.roundedBody(11))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
