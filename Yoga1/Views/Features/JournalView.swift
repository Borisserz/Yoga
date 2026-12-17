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

struct JournalView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \JournalEntryModel.date, order: .reverse) private var storedJournalEntries: [JournalEntryModel]

    @State private var animateBackground = false
    @State private var timelineNodePulse = false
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
        let shouldAnimateBackdrop = animateBackground && isRootVisible && activeFullScreen == nil && selectedPose == nil

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: shouldAnimateBackdrop)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        JournalWeeklyReflectionCard(
                            entries: recentReflectionInputs,
                            latestEntryModel: storedJournalEntries.first,
                            palette: palette
                        )

                        WeeklyActivityCard(
                            weeklyActivity: app.weeklyActivity,
                            completedMinutes: app.completedMinutes,
                            dailyGoalMinutes: app.sessionLengthMinutes,
                            streakDays: app.streakDays,
                            palette: palette
                        )

                        WeeklyBodyHeatmapCard(
                            sessions: app.sessions,
                            levelKey: app.onboardingLevelKey,
                            palette: palette,
                            isVisible: isRootVisible && activeFullScreen == nil && selectedPose == nil
                        ) { plan in
                            activeFullScreen = .quickPlan(plan)
                        }

                        PoseMasteryCardView(sessions: app.sessions) { pose in
                            selectedPose = pose
                        }

                        SanctuaryQuickLinkCard(totalXP: app.totalXP, palette: palette)

                        ReflectionEditorCard(palette: palette) { savedText in
                            app.addEntry(savedText)
                            HapticsManager.shared.playSuccess()
                        }

                        journalHistorySection(palette: palette)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .onAppear { isRootVisible = true }
            .onDisappear { isRootVisible = false }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Progress")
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
            .onAppear {
                animateBackground = !reduceMotion
                if reduceMotion {
                    timelineNodePulse = false
                } else {
                    withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                        timelineNodePulse = true
                    }
                }
            }
            .onDisappear { animateBackground = false }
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
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.primaryAccent.opacity(0.14))
                        .frame(width: 60, height: 60)
                    Image(systemName: "book.closed")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                }
                Text("Your journal is empty")
                    .font(SanctuaryFont.serifTitle(17))
                    .foregroundStyle(palette.textPrimary)
                Text("Save your first reflection above — it will show up here as the start of your practice story.")
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .sanctuaryGlass(cornerRadius: 22)
        } else {
            VStack(alignment: .leading, spacing: 18) {
                Text("Journal History")
                    .font(SanctuaryFont.serifTitle(20))
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 4)

                ForEach(Array(app.journalEntries.enumerated()), id: \.element.id) { index, entry in
                    JournalEntryRow(
                        entry: entry,
                        index: index,
                        isFirst: index == 0,
                        isLast: index == app.journalEntries.count - 1,
                        timelineNodePulse: timelineNodePulse,
                        entryDateFormatter: entryDateFormatter,
                        palette: palette
                    )
                }
            }
            .padding(.top, 4)
        }
    }
}

private struct WeeklyActivityCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isChartAnimated = false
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
        let yUpperBound = Double(maxMinutes) + max(4.0, Double(maxMinutes) * 0.18)

        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Weekly Activity")
                        .font(SanctuaryFont.serifTitle(20))
                        .foregroundStyle(palette.textPrimary)
                    Text("Your practice consistency this week")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Image(systemName: "waveform.path.ecg")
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
                .frame(minHeight: 136)
            } else {
                Chart {
                    ForEach(Array(weeklyActivity.enumerated()), id: \.offset) { item in
                        let isHighlighted = selectedDay == nil || selectedDay == item.element.label
                        BarMark(
                            x: .value("Day", item.element.label),
                            y: .value("Minutes", isChartAnimated ? Double(item.element.minutes) : 0.0)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [palette.primaryAccent, palette.secondaryAccent],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .opacity(isHighlighted ? 1.0 : 0.35)
                        .cornerRadius(6)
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
                        RuleMark(x: .value("Day", slot.label))
                            .foregroundStyle(palette.primaryAccent.opacity(0.28))
                            .lineStyle(StrokeStyle(lineWidth: 1.5))
                            .annotation(
                                position: .top,
                                alignment: .center,
                                spacing: 6,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                            ) {
                                Text("\(slot.label) · \(L("%lld min", slot.minutes))")
                                    .font(SanctuaryFont.roundedCaption(11))
                                    .foregroundStyle(palette.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(palette.elevatedSurface.opacity(0.95), in: Capsule())
                                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                            }
                    }
                }
                .chartYScale(domain: 0...yUpperBound)
                .chartXSelection(value: $selectedDay)
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(palette.border)
                        AxisValueLabel().foregroundStyle(palette.textSecondary).font(SanctuaryFont.roundedCaption(10))
                    }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisGridLine().foregroundStyle(palette.border.opacity(0.4))
                        AxisValueLabel().foregroundStyle(palette.textPrimary).font(SanctuaryFont.roundedCaption(10))
                    }
                }
                .frame(height: 170)
                .padding(.vertical, 4)
                .accessibilityLabel("Weekly practice minutes chart")
                .onChange(of: selectedDay) { oldValue, newValue in
                    if newValue != nil, newValue != oldValue {
                        HapticsManager.shared.playSelection()
                    }
                }
                .onAppear {
                    if reduceMotion {
                        isChartAnimated = true
                    } else {
                        withAnimation(.spring(response: 0.8, dampingFraction: 0.72).delay(0.15)) {
                            isChartAnimated = true
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                StatBadge(title: "Total minutes", value: "\(completedMinutes)", icon: "clock.fill", accent: palette.primaryAccent, palette: palette)
                StatBadge(title: "Streak", value: "\(streakDays)", icon: "flame.fill", accent: palette.secondaryAccent, palette: palette)
            }
        }
            .padding(20)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }
}

private struct WeeklyBodyHeatmapCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let sessions: [SessionRecord]
    let levelKey: String
    let palette: SanctuaryPalette
    let isVisible: Bool
    let onPracticeZone: (DailyPlan) -> Void

    @State private var selectedZone: BodyFocusZone?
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
        let selectAnim: Animation? = reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Balance Lotus")
                        .font(SanctuaryFont.serifTitle(20))
                        .foregroundStyle(palette.textPrimary)
                    Text("7-day harmony across your practice zones")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Text(L("%lld of %lld", summary.totalActiveZones, BodyFocusZone.allCases.count))
                    .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
            }

            YogaBodyMapView(
                mode: .heatmap(summary: summary, selectedZone: activeZone) { zone in
                    selectedZone = zone
                },
                palette: palette,
                height: 296,
                isVisible: isVisible
            )

            if let zone = activeZone {
                let load = summary.load(for: zone)
                let zoneColor = heatChipColor(for: load.normalizedIntensity)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(FlowBuilderEngine.focusZoneLabel(zone))
                            .font(SanctuaryFont.serifTitle(18))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                        Spacer()
                        Text("\(L("%lld sessions", load.sessionHits)) · \(L("%lld min", load.minutes))")
                            .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                            .foregroundStyle(load.sessionHits > 0 ? zoneColor : palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(palette.border.opacity(0.6))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [palette.heatLow, zoneColor],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(load.normalizedIntensity > 0 ? 12 : 0, geo.size.width * load.normalizedIntensity))
                        }
                    }
                    .frame(height: 6)

                    HStack(spacing: 10) {
                        if let suggestion = summary.neglectedZones.first, load.sessionHits > 0, suggestion != zone {
                            Text(L("Needs love: %@", FlowBuilderEngine.focusZoneLabel(suggestion)))
                                .font(SanctuaryFont.roundedBody(11))
                                .foregroundStyle(palette.secondaryAccent)
                                .lineLimit(2)
                        } else {
                            Text("Tap any area to inspect or launch a quick flow")
                                .font(SanctuaryFont.roundedBody(11))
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
                                .font(SanctuaryFont.roundedCaption(12))
                                .foregroundStyle(palette.isDark ? Color.black : Color.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(palette.primaryAccent, in: Capsule())
                        }
                        .buttonStyle(.tactile)
                    }
                }
                .padding(14)
                .sanctuaryGlass(cornerRadius: SanctuaryRadius.card)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BodyFocusZone.allCases, id: \.self) { zone in
                        let isSelected = activeZone == zone
                        let load = summary.load(for: zone)
                        Button {
                            withAnimation(selectAnim) { selectedZone = zone }
                            HapticsManager.shared.playSelection()
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(heatChipColor(for: load.normalizedIntensity))
                                    .frame(width: 7, height: 7)
                                Text(FlowBuilderEngine.focusZoneLabel(zone))
                                    .font(SanctuaryFont.roundedCaption(11))
                            }
                            .foregroundStyle(isSelected ? (palette.isDark ? Color.black : Color.white) : palette.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? palette.primaryAccent : palette.elevatedSurface.opacity(0.85),
                                in: Capsule()
                            )
                            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 10) {
                Text("Intensity")
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.textSecondary)
                legendDot(color: palette.heatLow, label: "Light")
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [palette.heatLow, palette.heatMid, palette.heatHigh],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 56, height: 5)
                legendDot(color: palette.heatHigh, label: "High")
                Spacer()
            }
        }
        .padding(20)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
        .onChange(of: sessions.count) { _, _ in
            summary = BodyHeatmapAnalytics.compute(sessions: sessions)
        }
        .onChange(of: sessions.first?.id) { _, _ in
            summary = BodyHeatmapAnalytics.compute(sessions: sessions)
        }
    }

    private func heatChipColor(for intensity: Double) -> Color {
        guard intensity > 0.01 else { return palette.border }
        if intensity >= 0.75 { return palette.heatHigh }
        if intensity >= 0.40 { return palette.heatMid }
        return palette.heatLow
    }

    private func legendDot(color: Color, label: LocalizedStringKey) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
                .font(SanctuaryFont.roundedCaption(10))
                .foregroundStyle(palette.textSecondary)
        }
    }
}

private struct SanctuaryQuickLinkCard: View {
    let totalXP: Int
    let palette: SanctuaryPalette

    var body: some View {
        let stage = SanctuaryStage.stage(forXP: totalXP)

        NavigationLink {
            SanctuaryView()
        } label: {
            HStack(spacing: 14) {
                if BundledAssetRegistry.hasImage(named: stage.assetName) {
                    SanctuaryArtworkPortal(assetName: stage.assetName, size: 48, shape: .rounded(14), borderWidth: 1.0, shadowRadius: 4)
                } else {
                    ZStack {
                        Circle().fill(palette.primaryAccent.opacity(0.16)).frame(width: 48, height: 48)
                        Image(systemName: stage.symbolName).font(.system(size: 20, weight: .semibold)).foregroundStyle(palette.primaryAccent)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Living Sanctuary").font(SanctuaryFont.serifTitle(17)).foregroundStyle(palette.textPrimary)
                    Text(stage.title).font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Text(L("%lld XP", totalXP))
                    .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(16)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: palette.primaryAccent.opacity(palette.isDark ? 0.14 : 0.08))
        }
        .buttonStyle(.plain)
    }
}

private struct ReflectionEditorCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isEditorFocused: Bool
    @State private var draft = ""
    @State private var editorPulse = false

    let palette: SanctuaryPalette
    let onSave: (String) -> Void

    var body: some View {
        let trimmedEmpty = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let activeForeground: Color = palette.isDark ? .black : .white

        VStack(alignment: .leading, spacing: 14) {
            Text("Reflect on your practice")
                .font(SanctuaryFont.serifTitle(18))
                .foregroundStyle(palette.textPrimary)

            TextEditor(text: $draft)
                .scrollContentBackground(.hidden)
                .focused($isEditorFocused)
                .frame(height: 100)
                .padding(12)
                .background(palette.elevatedSurface.opacity(palette.isDark ? 0.60 : 0.85), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(isEditorFocused ? palette.primaryAccent : palette.border, lineWidth: isEditorFocused ? 1.5 : 1.0)
                        .shadow(color: palette.primaryAccent.opacity(isEditorFocused ? (editorPulse ? 0.35 : 0.12) : 0.0), radius: 6)
                )
                .foregroundStyle(palette.textPrimary)
                .onChange(of: isEditorFocused) { _, _ in resetEditorPulse() }
                .onAppear { resetEditorPulse() }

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
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(trimmedEmpty ? palette.textSecondary : activeForeground)
                        .padding(.horizontal, 22).padding(.vertical, 12)
                        .background(trimmedEmpty ? AnyShapeStyle(palette.elevatedSurface) : AnyShapeStyle(palette.primaryAccent), in: Capsule())
                        .overlay(Capsule().strokeBorder(trimmedEmpty ? palette.border : .clear, lineWidth: 1))
                }
                .disabled(trimmedEmpty)
                .buttonStyle(.tactile)
            }
        }
        .padding(20)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func resetEditorPulse() {
        guard !reduceMotion else { editorPulse = false; return }
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) { editorPulse = true }
    }
}

private struct StatBadge: View {
    let title: LocalizedStringKey
    let value: String
    let icon: String
    let accent: Color
    let palette: SanctuaryPalette

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(accent.opacity(0.16)).frame(width: 40, height: 40)
                Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(accent)
            }
            Text(value).font(SanctuaryFont.roundedMetric(20)).foregroundStyle(palette.textPrimary)
            Text(title).font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: accent.opacity(palette.isDark ? 0.12 : 0.07))
    }
}

private struct JournalEntryRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: JournalEntry
    let index: Int
    let isFirst: Bool
    let isLast: Bool
    let timelineNodePulse: Bool
    let entryDateFormatter: DateFormatter
    let palette: SanctuaryPalette
    @State private var animateIn = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                ZStack {
                    Circle().stroke(palette.primaryAccent, lineWidth: 2).frame(width: 18, height: 18)
                    Circle().fill(palette.primaryAccent).frame(width: 8, height: 8)
                    if isFirst && !reduceMotion {
                        Circle().stroke(palette.primaryAccent.opacity(0.4), lineWidth: 1).frame(width: 26, height: 26)
                            .scaleEffect(timelineNodePulse ? 1.35 : 0.95).opacity(timelineNodePulse ? 0.0 : 1.0)
                    }
                }
                .frame(height: 26)

                if !isLast {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(LinearGradient(colors: [palette.primaryAccent.opacity(0.45), palette.border], startPoint: .top, endPoint: .bottom))
                        .frame(width: 2).frame(minHeight: 56)
                }
            }
            .padding(.top, 4)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entryDateFormatter.string(from: entry.date)).font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.primaryAccent)
                    Spacer()
                    Image(systemName: "quote.opening").font(.caption2).foregroundStyle(palette.textSecondary.opacity(0.5))
                }
                Text(entry.text).font(SanctuaryFont.roundedBody(14)).foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading).lineSpacing(3)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
        .offset(y: (animateIn || reduceMotion) ? 0 : 20).opacity((animateIn || reduceMotion) ? 1 : 0)
        .onAppear {
            if reduceMotion { animateIn = true } else {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.78).delay(Double(index) * 0.05)) { animateIn = true }
            }
        }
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
