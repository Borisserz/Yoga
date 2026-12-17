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
    @Namespace private var periodNamespace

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
            let milestone = Self.nextMilestone(for: app.completedMinutes)
            let target = Double(app.completedMinutes) / Double(max(1, milestone))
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
                    .sanctuaryGlass(cornerRadius: 20, interactive: true)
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
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy, value: app.completedMinutes)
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

            Text(L("%lld / %lld min", app.completedMinutes, Self.nextMilestone(for: app.completedMinutes)))
                .font(SanctuaryFont.roundedCaption(12))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.vertical, 8)
    }

    private func weeklyDistributionCard(palette: SanctuaryPalette) -> some View {
        let slots = periodSlots
        let periodMinutes = slots.reduce(0) { $0 + $1.minutes }
        let periodSubtitle = selectedPeriod == .sevenDays
            ? L("stats.distribution.7d_subtitle", periodMinutes)
            : L("stats.distribution.30d_subtitle", periodMinutes)
        let chipAnim: Animation? = reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.78)

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedPeriod == .sevenDays ? "Weekly Distribution" : "Monthly Distribution")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(palette.textPrimary)
                    Text(periodSubtitle)
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy, value: periodMinutes)
                }
                Spacer()
                HStack(spacing: 4) {
                    ForEach(StatsPeriod.allCases, id: \.self) { period in
                        let isSelected = (selectedPeriod == period)
                        Button {
                            withAnimation(chipAnim) {
                                selectedPeriod = period
                                selectedSlotID = nil
                            }
                            HapticsManager.shared.playSelection()
                        } label: {
                            Text(period.localizedTitle)
                                .font(SanctuaryFont.roundedCaption(11))
                                .foregroundStyle(isSelected ? (palette.isDark ? Color.black : Color.white) : palette.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(palette.primaryAccent)
                                            .matchedGeometryEffect(id: "minutesPeriodPill", in: periodNamespace)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(palette.elevatedSurface.opacity(0.85), in: Capsule())
                .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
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
                .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8), value: selectedPeriod)
            }
        }
        .padding(20)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }

    private func metricsGrid(palette: SanctuaryPalette) -> some View {
        let avgMinutes = app.sessions.isEmpty
            ? 0
            : Int((Double(app.completedMinutes) / Double(app.sessions.count)).rounded())

        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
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
                color: palette.secondaryAccent,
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
                .foregroundStyle(
                    LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .bottom, endPoint: .top)
                )
                .opacity(isHighlighted ? 1.0 : 0.35)
                .cornerRadius(isThirtyDays ? 3 : 6)
            }

            if dailyGoalMinutes > 0 {
                RuleMark(y: .value("Daily Goal", dailyGoalMinutes))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                    .foregroundStyle(palette.secondaryAccent.opacity(0.65))
                    .annotation(position: .top, alignment: .trailing) {
                        if selectedSlot == nil {
                            Text(L("Goal: %lld min", dailyGoalMinutes))
                                .font(SanctuaryFont.roundedCaption(9))
                                .foregroundStyle(palette.secondaryAccent)
                        }
                    }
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
                            .background(palette.elevatedSurface.opacity(0.95), in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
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
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(palette.border)
                AxisValueLabel()
                    .foregroundStyle(palette.textSecondary)
                    .font(.system(size: 9, weight: .semibold))
            }
        }
        .chartXAxis {
            if !isThirtyDays {
                AxisMarks { value in
                    AxisGridLine().foregroundStyle(palette.border.opacity(0.6))
                    AxisValueLabel {
                        if let id = value.as(String.self),
                           let slot = slots.first(where: { $0.id == id }) {
                            Text(slot.axisLabel)
                                .foregroundStyle(palette.textPrimary)
                                .font(SanctuaryFont.roundedCaption(10))
                        }
                    }
                }
            } else {
                AxisMarks(values: thirtyDayAxisTickIDs) { value in
                    AxisGridLine().foregroundStyle(palette.border.opacity(0.5))
                    AxisValueLabel {
                        if let id = value.as(String.self),
                           let slot = slots.first(where: { $0.id == id }) {
                            Text(slot.axisLabel)
                                .foregroundStyle(palette.textSecondary)
                                .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                        }
                    }
                }
            }
        }
        .frame(height: 170)
        .padding(.vertical, 4)
        .accessibilityLabel(isThirtyDays ? "Monthly practice minutes chart" : "Weekly practice minutes chart")
        .onAppear {
            if reduceMotion {
                isChartAnimated = true
            } else {
                withAnimation(.spring(response: 0.75, dampingFraction: 0.76).delay(0.1)) {
                    isChartAnimated = true
                }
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
                Text(verbatim: valueText)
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
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
