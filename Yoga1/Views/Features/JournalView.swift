internal import SwiftUI
internal import Charts
import SwiftData

private enum JournalFullScreen: Identifiable {
    case camera(YogaPose)
    case practice(YogaPose)
    case quickPlan(DailyPlan)

    var id: String {
        switch self {
        case .camera(let pose): return "camera-\(pose.key)"
        case .practice(let pose): return "practice-\(pose.key)"
        case .quickPlan(let plan): return "plan-\(plan.id)"
        }
    }
}

private enum ProgressSegment: Int, CaseIterable, Identifiable {
    case overview
    case body
    case journal

    var id: Int { rawValue }
}

struct JournalView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \JournalEntryModel.date, order: .reverse) private var storedJournalEntries: [JournalEntryModel]

    @State private var selectedSegment: ProgressSegment = .overview
    @State private var isRootVisible = true
    @State private var selectedPose: YogaPose?
    @State private var activeFullScreen: JournalFullScreen?
    @State private var pendingFullScreen: JournalFullScreen?

    init() {}

    private static let cachedEntryDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLanguageManager.formattingLocale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    private var entryDateFormatter: DateFormatter {
        let fmt = Self.cachedEntryDateFormatter
        fmt.locale = AppLanguageManager.formattingLocale
        return fmt
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Picker("Progress", selection: $selectedSegment) {
                        Text("Weekly Activity").tag(ProgressSegment.overview)
                        Text("Balance Lotus").tag(ProgressSegment.body)
                        Text("Journal History").tag(ProgressSegment.journal)
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: selectedSegment)

                    switch selectedSegment {
                    case .overview:
                        WeeklyActivityCard(
                            weeklyActivity: app.weeklyActivity,
                            completedMinutes: app.completedMinutes,
                            dailyGoalMinutes: app.sessionLengthMinutes,
                            streakDays: app.streakDays,
                            palette: palette
                        )

                        JournalWeeklyReflectionCard(
                            entries: recentReflectionInputs,
                            latestEntryModel: storedJournalEntries.first,
                            palette: palette
                        )

                    case .body:
                        WeeklyBodyHeatmapCard(
                            sessions: app.sessions,
                            levelKey: app.onboardingLevelKey,
                            palette: palette,
                            isVisible: isRootVisible && activeFullScreen == nil && selectedPose == nil
                        ) { plan in
                            activeFullScreen = .quickPlan(plan)
                        }

                        FlexibilityProgressCard(sessions: app.sessions) { pose in
                            activeFullScreen = .camera(pose)
                        }

                        PoseMasteryCardView(sessions: app.sessions) { pose in
                            selectedPose = pose
                        }

                    case .journal:
                        ReflectionEditorCard(palette: palette) { savedText in
                            app.addEntry(savedText)
                            HapticsManager.shared.playSuccess()
                        }

                        journalHistorySection(palette: palette)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(palette.background.ignoresSafeArea())
            .onAppear { isRootVisible = true }
            .onDisappear { isRootVisible = false }
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    CircadianLiveClockPill()
                }
            }
            .sheet(item: $selectedPose, onDismiss: {
                if let pending = pendingFullScreen {
                    pendingFullScreen = nil
                    activeFullScreen = pending
                }
            }) { pose in
                AIPoseGuideView(
                    pose: pose,
                    onStartCamera: {
                        pendingFullScreen = .camera(pose)
                    },
                    onStartPractice: {
                        pendingFullScreen = .practice(pose)
                    }
                )
            }
            .fullScreenCover(item: $activeFullScreen) { destination in
                switch destination {
                case .camera(let pose):
                    AICameraSessionView(poseKey: pose.key)
                case .practice(let pose):
                    StandardPosePracticeView(pose: pose)
                case .quickPlan(let plan):
                    GuidedSessionView(plan: plan)
                }
            }
        }
    }

    private var recentReflectionInputs: [(moodKey: String, text: String)] {
        if !storedJournalEntries.isEmpty {
            return storedJournalEntries.prefix(7).map { (moodKey: $0.moodKey, text: $0.text) }
        }
        return app.journalEntries.prefix(7).map { (moodKey: app.moodKey, text: $0.text) }
    }

    @ViewBuilder
    private func journalHistorySection(palette: SanctuaryPalette) -> some View {
        if app.journalEntries.isEmpty {
            ContentUnavailableView(
                "Your journal is empty",
                systemImage: "book.closed",
                description: Text("Save your first reflection above — it will show up here as the start of your practice story.")
            )
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Journal History")
                    .font(SanctuaryFont.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 2)

                LazyVStack(spacing: 12) {
                    ForEach(app.journalEntries) { entry in
                        JournalEntryRow(
                            entry: entry,
                            entryDateFormatter: entryDateFormatter,
                            palette: palette
                        )
                    }
                }
            }
        }
    }
}

private struct WeeklyActivityCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedDay: String?

    let weeklyActivity: [(label: String, minutes: Int)]
    let completedMinutes: Int
    let dailyGoalMinutes: Int
    let streakDays: Int
    let palette: SanctuaryPalette

    private var hasWeeklyPractice: Bool {
        weeklyActivity.contains { $0.minutes > 0 }
    }

    private var selectedSlot: (label: String, minutes: Int)? {
        guard let selectedDay else { return nil }
        return weeklyActivity.first { $0.label == selectedDay }
    }

    var body: some View {
        let maxMinutes = max(dailyGoalMinutes, weeklyActivity.map(\.minutes).max() ?? 0, 10)
        let yUpperBound = Double(maxMinutes) + max(5.0, Double(maxMinutes) * 0.22)

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Weekly Activity")
                        .font(SanctuaryFont.sectionTitle)
                        .foregroundStyle(palette.textPrimary)
                    Text("Your practice consistency this week")
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                if dailyGoalMinutes > 0 {
                    Text(L("Goal: %lld min", dailyGoalMinutes))
                        .font(.system(.footnote, design: .rounded).weight(.medium).monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                }
            }

            if !hasWeeklyPractice {
                FeatureEmptyStateView(
                    systemImage: "chart.bar.xaxis",
                    title: "No sessions recorded this week yet.",
                    description: "Complete a practice to see your weekly distribution.",
                    accent: palette.primaryAccent,
                    compact: true
                )
                .frame(minHeight: 136)
            } else {
                Chart {
                    ForEach(Array(weeklyActivity.enumerated()), id: \.offset) { item in
                        let isHighlighted = selectedDay == nil || selectedDay == item.element.label
                        BarMark(
                            x: .value("Day", item.element.label),
                            y: .value("Minutes", Double(item.element.minutes))
                        )
                        .foregroundStyle(palette.primaryAccent)
                        .opacity(isHighlighted ? 1.0 : 0.35)
                        .cornerRadius(6)
                    }

                    if dailyGoalMinutes > 0 {
                        RuleMark(y: .value("Daily Goal", dailyGoalMinutes))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(palette.textTertiary)
                    }

                    if let slot = selectedSlot {
                        RuleMark(x: .value("Day", slot.label))
                            .foregroundStyle(palette.primaryAccent.opacity(0.25))
                            .lineStyle(StrokeStyle(lineWidth: 1.5))
                            .annotation(
                                position: .top,
                                alignment: .center,
                                spacing: 6,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                            ) {
                                Text("\(slot.label) · \(L("%lld min", slot.minutes))")
                                    .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                                    .foregroundStyle(palette.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(palette.elevatedSurface, in: Capsule())
                            }
                    }
                }
                .chartYScale(domain: 0...yUpperBound)
                .chartXSelection(value: $selectedDay)
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(palette.border)
                        AxisValueLabel()
                            .foregroundStyle(palette.textSecondary)
                            .font(.caption)
                    }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel()
                            .foregroundStyle(palette.textPrimary)
                            .font(.caption)
                    }
                }
                .frame(height: 176)
                .accessibilityLabel("Weekly practice minutes chart")
                .sensoryFeedback(.selection, trigger: selectedDay)
            }

            Divider().overlay(palette.border)

            HStack(spacing: 0) {
                InlineMetricBlock(
                    title: "Total minutes",
                    value: "\(completedMinutes)",
                    icon: "clock.fill",
                    accent: palette.primaryAccent,
                    palette: palette
                )

                Divider()
                    .overlay(palette.border)
                    .frame(height: 36)

                InlineMetricBlock(
                    title: "Streak",
                    value: "\(streakDays)",
                    icon: "flame.fill",
                    accent: palette.streakFlame,
                    palette: palette
                )
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }
}

private struct InlineMetricBlock: View {
    let title: LocalizedStringKey
    let value: String
    let icon: String
    let accent: Color
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                Text(value)
                    .font(SanctuaryFont.roundedMetric(22))
                    .foregroundStyle(palette.textPrimary)
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct WeeklyBodyHeatmapCard: View {
    let sessions: [SessionRecord]
    let levelKey: String
    let palette: SanctuaryPalette
    let isVisible: Bool
    let onPracticeZone: (DailyPlan) -> Void

    @State private var selectedZone: BodyFocusZone?
    @State private var showAnatomicalBody = true
    @State private var summary: WeeklyBodyHeatmapSummary

    init(
        sessions: [SessionRecord],
        levelKey: String,
        palette: SanctuaryPalette,
        isVisible: Bool = true,
        onPracticeZone: @escaping (DailyPlan) -> Void
    ) {
        self.sessions = sessions
        self.levelKey = levelKey
        self.palette = palette
        self.isVisible = isVisible
        self.onPracticeZone = onPracticeZone
        _summary = State(initialValue: BodyHeatmapAnalytics.compute(sessions: sessions))
    }

    var body: some View {
        let activeZone = selectedZone ?? summary.dominantZone ?? summary.neglectedZones.first

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Balance Lotus")
                        .font(SanctuaryFont.sectionTitle)
                        .foregroundStyle(palette.textPrimary)
                    Text("7-day harmony across your practice zones")
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Text(L("%lld of %lld", summary.totalActiveZones, BodyFocusZone.allCases.count))
                    .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(palette.accentSurface, in: Capsule())
            }

            Picker("Body View", selection: $showAnatomicalBody) {
                Text("Muscles").tag(true)
                Text("Lotus").tag(false)
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: showAnatomicalBody)

            if showAnatomicalBody {
                YogaAnatomicalBodyView(
                    muscleIntensities: weeklyMuscleIntensities,
                    highlightedZone: activeZone,
                    palette: palette,
                    height: 304,
                    initialShowBack: false,
                    showGenderToggle: true,
                    isVisible: isVisible
                ) { _, mappedZone in
                    if let mappedZone {
                        selectedZone = mappedZone
                    }
                }
            } else {
                YogaBodyMapView(
                    mode: .heatmap(summary: summary, selectedZone: activeZone) { zone in
                        selectedZone = zone
                    },
                    palette: palette,
                    height: 292,
                    isVisible: isVisible
                )
            }

            if let zone = activeZone {
                let load = summary.load(for: zone)
                let zoneColor = heatChipColor(for: load.normalizedIntensity)

                Divider().overlay(palette.border)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(FlowBuilderEngine.focusZoneLabel(zone))
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(L("%lld sessions", load.sessionHits)) · \(L("%lld min", load.minutes))")
                            .font(.system(.footnote, design: .rounded).weight(.medium).monospacedDigit())
                            .foregroundStyle(load.sessionHits > 0 ? zoneColor : palette.textSecondary)
                    }

                    SanctuaryProgressBar(
                        progress: load.normalizedIntensity,
                        tint: zoneColor,
                        trackColor: palette.subtleFill,
                        height: 5
                    )

                    HStack(spacing: 12) {
                        if let suggestion = summary.neglectedZones.first, load.sessionHits > 0, suggestion != zone {
                            Text(L("Needs love: %@", FlowBuilderEngine.focusZoneLabel(suggestion)))
                                .font(.footnote)
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(2)
                        } else {
                            Text("Tap any area to inspect or launch a quick flow")
                                .font(.footnote)
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(2)
                        }

                        Spacer(minLength: 4)

                        Button {
                            let goal: FlowGoal = (zone == .calm) ? .stressRelief : .mobility
                            let request = FlowBuilderRequest(
                                goal: goal,
                                focusZones: [zone],
                                level: AdaptivePlanEngine.level(for: levelKey),
                                durationMinutes: 10,
                                includeBreathing: true
                            )
                            let plan = FlowBuilderEngine.build(request: request).toDailyPlan()
                            guard !plan.poses.isEmpty else { return }
                            HapticsManager.shared.playLightImpact()
                            onPracticeZone(plan)
                        } label: {
                            Label("Practice this zone", systemImage: "play.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(palette.onPrimaryAccent)
                                .lineLimit(1)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(palette.primaryAccent, in: Capsule())
                        }
                        .buttonStyle(.tactile)
                    }
                }
            }

            HStack(spacing: 10) {
                Text("Intensity")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                legendDot(color: palette.heatLow, label: "Light")
                legendDot(color: palette.heatHigh, label: "High")
                Spacer()
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
        .onChange(of: sessions.count) { _, _ in
            summary = BodyHeatmapAnalytics.compute(sessions: sessions)
        }
        .onChange(of: sessions.first?.id) { _, _ in
            summary = BodyHeatmapAnalytics.compute(sessions: sessions)
        }
    }

    private var weeklyMuscleIntensities: [String: Double] {
        var result: [String: Double] = [:]
        for zone in BodyFocusZone.allCases {
            let intensity = summary.load(for: zone).normalizedIntensity
            guard intensity > 0.01 else { continue }
            for slug in YogaAnatomyData.muscleSlugs(for: zone) {
                result[slug] = max(result[slug] ?? 0, intensity)
            }
        }
        return result
    }

    private func heatChipColor(for intensity: Double) -> Color {
        guard intensity > 0.01 else { return palette.textTertiary }
        if intensity >= 0.75 { return palette.heatHigh }
        if intensity >= 0.40 { return palette.heatMid }
        return palette.heatLow
    }

    private func legendDot(color: Color, label: LocalizedStringKey) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
        }
    }
}

private struct ReflectionEditorCard: View {
    @FocusState private var isEditorFocused: Bool
    @State private var draft = ""

    let palette: SanctuaryPalette
    let onSave: (String) -> Void

    var body: some View {
        let trimmedEmpty = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        VStack(alignment: .leading, spacing: 12) {
            Text("Reflect on your practice")
                .font(.headline)
                .foregroundStyle(palette.textPrimary)

            TextEditor(text: $draft)
                .scrollContentBackground(.hidden)
                .focused($isEditorFocused)
                .frame(minHeight: 96)
                .padding(12)
                .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))
                .foregroundStyle(palette.textPrimary)

            HStack {
                Spacer()
                Button {
                    let saved = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !saved.isEmpty else { return }
                    isEditorFocused = false
                    onSave(saved)
                    draft = ""
                } label: {
                    Text("Save reflections")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(trimmedEmpty ? palette.textSecondary : palette.onPrimaryAccent)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background(trimmedEmpty ? palette.subtleFill : palette.primaryAccent, in: Capsule())
                }
                .disabled(trimmedEmpty)
                .buttonStyle(.tactile)
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct JournalEntryRow: View {
    let entry: JournalEntry
    let entryDateFormatter: DateFormatter
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entryDateFormatter.string(from: entry.date))
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.primaryAccent)
            Text(entry.text)
                .font(.body)
                .foregroundStyle(palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                .lineSpacing(3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

#Preview {
    JournalView()
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
        .environment(AIProxyService.shared)
        .modelContainer(for: JournalEntryModel.self, inMemory: true)
}
