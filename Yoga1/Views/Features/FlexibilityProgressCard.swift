internal import SwiftUI
internal import Charts

/// On-device Flexibility Progress Tracker: compares your AI pose accuracy and joint angles
/// across 7 Days, Month, or Year — processed strictly on device with zero camera photos saved.
struct FlexibilityProgressCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let sessions: [SessionRecord]
    let onRecordPose: (YogaPose) -> Void

    @State private var store = FlexibilitySnapshotStore.shared
    @State private var selectedTimeframe: FlexibilityTimeframe = .month
    @State private var selectedPoseKey: String = "downward_dog"

    private var poseKeys: [String] {
        store.availablePoseKeys(sessions: sessions)
    }

    private var activePose: YogaPose {
        YogaLibrary.poses.first(where: { $0.key == selectedPoseKey })
            ?? YogaLibrary.poses.first(where: { $0.key == poseKeys.first })
            ?? YogaLibrary.poses[0]
    }

    private var comparison: FlexibilityComparison? {
        store.comparison(
            for: activePose.key,
            timeframe: selectedTimeframe,
            sessions: sessions
        )
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeComparison = comparison

        VStack(alignment: .leading, spacing: 16) {
            headerSection(comparison: activeComparison, palette: palette)

            Picker("Timeframe", selection: $selectedTimeframe) {
                ForEach(FlexibilityTimeframe.allCases) { tf in
                    Text(tf.title).tag(tf)
                }
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: selectedTimeframe)

            poseSelectorStrip(palette: palette)

            if let activeComparison {
                beforeAfterComparisonSection(activeComparison, palette: palette)

                if activeComparison.allSamples.count >= 2 {
                    progressionChart(samples: activeComparison.allSamples, palette: palette)
                }
            } else {
                emptyBaselineView(palette: palette)
            }

            Button {
                HapticsManager.shared.playLightImpact()
                onRecordPose(activePose)
            } label: {
                Label("Practice with AI Camera", systemImage: "camera.viewfinder")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.onPrimaryAccent)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background(palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)

            Label("Processed on device — camera video is never saved", systemImage: "lock.fill")
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
        .onAppear {
            if let first = poseKeys.first, !poseKeys.contains(selectedPoseKey) {
                selectedPoseKey = first
            }
        }
    }

    private func headerSection(comparison: FlexibilityComparison?, palette: SanctuaryPalette) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Flexibility Progress")
                    .font(SanctuaryFont.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("Track your pose accuracy and joint angles over time")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 4)

            if let comparison, comparison.hasDistinctPair {
                let delta = comparison.accuracyDelta
                let positive = delta >= 0
                let tint = positive ? palette.primaryAccent : palette.streakFlame
                Text("\(positive ? "+" : "")\(delta)%")
                    .font(.system(.footnote, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(tint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(tint.opacity(palette.isDark ? 0.18 : 0.12), in: Capsule())
            }
        }
    }

    private func poseSelectorStrip(palette: SanctuaryPalette) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(poseKeys, id: \.self) { key in
                    let isSelected = (key == activePose.key)
                    let hasData = store.comparison(for: key, timeframe: selectedTimeframe, sessions: sessions) != nil
                    Button {
                        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                            selectedPoseKey = key
                        }
                        HapticsManager.shared.playSelection()
                    } label: {
                        HStack(spacing: 6) {
                            if hasData {
                                Circle()
                                    .fill(isSelected ? palette.onPrimaryAccent : palette.primaryAccent)
                                    .frame(width: 6, height: 6)
                            }
                            Text(YogaLibrary.displayName(forKey: key))
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                        }
                        .foregroundStyle(isSelected ? palette.onPrimaryAccent : palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(isSelected ? palette.primaryAccent : palette.subtleFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func beforeAfterComparisonSection(_ comparison: FlexibilityComparison, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 10) {
            comparisonTile(
                badge: comparison.hasDistinctPair ? L("Earlier") : L("Baseline"),
                sample: comparison.earlier,
                isRecent: false,
                palette: palette
            )

            if comparison.hasDistinctPair {
                comparisonTile(
                    badge: Calendar.current.isDateInToday(comparison.recent.date) ? L("Today") : L("Recent"),
                    sample: comparison.recent,
                    isRecent: true,
                    palette: palette
                )
            } else {
                VStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(palette.primaryAccent)
                    Text("Complete another AI session to see your delta")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 162)
                .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous))
            }
        }
    }

    private func comparisonTile(
        badge: String,
        sample: FlexibilityTrendSample,
        isRecent: Bool,
        palette: SanctuaryPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                ZStack {
                    palette.elevatedSurface
                    AnimatedPoseView(pose: activePose, size: 78, animateFrames: false)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 118)

                Text(badge)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isRecent ? palette.onPrimaryAccent : .white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        isRecent ? palette.primaryAccent : Color.black.opacity(0.55),
                        in: Capsule()
                    )
                    .padding(7)
            }
            .clipShape(RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))

            HStack(alignment: .firstTextBaseline) {
                Text("\(sample.accuracy)%")
                    .font(SanctuaryFont.roundedMetric(18))
                    .foregroundStyle(isRecent ? palette.primaryAccent : palette.textPrimary)
                if let angle = sample.angleDegrees {
                    Text("\(angle)°")
                        .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer(minLength: 2)
            }

            Text(sample.date.formatted(date: .abbreviated, time: .omitted))
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous))
    }

    private func progressionChart(samples: [FlexibilityTrendSample], palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("flexibility.trend_caption", selectedTimeframe.title, samples.count))
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.textSecondary)

            Chart(samples) { sample in
                AreaMark(
                    x: .value("Date", sample.date),
                    y: .value("Score", sample.accuracy)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(palette.primaryAccent.opacity(0.12))

                LineMark(
                    x: .value("Date", sample.date),
                    y: .value("Score", sample.accuracy)
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .foregroundStyle(palette.primaryAccent)

                PointMark(
                    x: .value("Date", sample.date),
                    y: .value("Score", sample.accuracy)
                )
                .symbolSize(30)
                .foregroundStyle(palette.primaryAccent)
            }
            .chartYScale(domain: 0...100)
            .chartYAxis {
                AxisMarks(position: .leading, values: [50, 100]) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(palette.border)
                    AxisValueLabel {
                        if let v = value.as(Int.self) {
                            Text("\(v)%")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) {
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(height: 112)
        }
    }

    private func emptyBaselineView(palette: SanctuaryPalette) -> some View {
        HStack(spacing: 14) {
            AnimatedPoseView(pose: activePose, size: 68, animateFrames: false)

            VStack(alignment: .leading, spacing: 4) {
                Text(L("flexibility.baseline_title", activePose.name))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text("Practice with AI Camera to record your first baseline and track progress over 7 days, a month, or a year.")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous))
    }
}
