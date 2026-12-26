internal import SwiftUI
internal import Charts

struct AIDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var ringProgress: Double = 0
    @State private var selectedSessionIndex: Int?

    private struct AccuracyTrendPoint: Identifiable {
        let index: Int
        let score: Int
        let poseName: String
        var id: Int { index }
    }

    private var aiSessions: [SessionRecord] {
        app.sessions
            .filter { $0.accuracy != nil }
            .sorted { $0.date < $1.date }
    }

    private var trendPoints: [AccuracyTrendPoint] {
        let slice = Array(aiSessions.suffix(12))
        return slice.enumerated().compactMap { offset, session in
            guard let acc = session.accuracy else { return nil }
            let pct = min(100, max(0, Int((acc * 100).rounded())))
            let name = session.poseKey.map { YogaLibrary.displayName(forKey: $0) } ?? L("General session")
            return AccuracyTrendPoint(index: offset + 1, score: pct, poseName: name)
        }
    }

    private var averageScore: Int {
        let scores = aiSessions.compactMap { $0.accuracy }
        guard !scores.isEmpty else { return 0 }
        return Int(((scores.reduce(0, +) / Double(scores.count)) * 100).rounded())
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    heroAccuracyDial(palette: palette)
                    statCardsRow(palette: palette)
                    accuracyTrendSection(palette: palette)
                    calibrationGuideSection(palette: palette)

                    if !aiSessions.isEmpty {
                        accuracyHistorySection(palette: palette)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Pose Accuracy")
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
            let target = Double(app.lastSessionScore) / 100.0
            withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)) {
                ringProgress = target
            }
        }
    }

    private func calibrationGuideSection(palette: SanctuaryPalette) -> some View {
        AICalibrationGuideCard(palette: palette)
    }

    private func heroAccuracyDial(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(palette.subtleFill, lineWidth: 12)
                    .frame(width: 148, height: 148)

                Circle()
                    .trim(from: 0, to: CGFloat(min(1.0, max(0.0, ringProgress))))
                    .stroke(
                        palette.primaryAccent,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .frame(width: 148, height: 148)
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 2) {
                    if app.lastSessionScore > 0 {
                        Text("\(Int((ringProgress * 100).rounded()))%")
                            .font(SanctuaryFont.roundedMetric(34))
                            .foregroundStyle(palette.textPrimary)
                        Text("Last Accuracy")
                            .font(SanctuaryFont.roundedCaption(11))
                            .foregroundStyle(palette.textSecondary)
                    } else {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 32))
                            .foregroundStyle(palette.textSecondary.opacity(0.6))
                        Text("No Data")
                            .font(SanctuaryFont.roundedCaption(12))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
            .frame(width: 164, height: 164)

            Text("Pose Accuracy Score")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.textPrimary)
        }
        .frame(maxWidth: .infinity)
    }

    private func statCardsRow(palette: SanctuaryPalette) -> some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text("AI Sessions")
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.textSecondary)
                Text("\(aiSessions.count)")
                    .font(SanctuaryFont.roundedMetric(24))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)

            VStack(alignment: .leading, spacing: 6) {
                Text("Average Score")
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.textSecondary)
                Text(averageScore > 0 ? "\(averageScore)%" : "—")
                    .font(SanctuaryFont.roundedMetric(24))
                    .foregroundStyle(palette.primaryAccent)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
    }

    private func accuracyTrendSection(palette: SanctuaryPalette) -> some View {
        let points = trendPoints
        let selectedPoint = selectedSessionIndex.flatMap { idx in points.first { $0.index == idx } }

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accuracy Trend")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(palette.textPrimary)
                    Text("Recent AI posture form precision")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Text("90%")
                    .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }

            if points.count < 2 {
                FeatureEmptyStateView(
                    systemImage: "chart.xyaxis.line",
                    title: "Complete at least 2 AI sessions",
                    description: "Your posture accuracy curve appears here once you have 2 or more AI sessions.",
                    accent: palette.primaryAccent,
                    compact: true
                )
                .frame(minHeight: 136)
            } else {
                Chart {
                    ForEach(points) { pt in
                        AreaMark(
                            x: .value("Session", pt.index),
                            y: .value("Accuracy", pt.score)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(palette.primaryAccent.opacity(0.10))

                        LineMark(
                            x: .value("Session", pt.index),
                            y: .value("Accuracy", pt.score)
                        )
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(palette.primaryAccent)

                        PointMark(
                            x: .value("Session", pt.index),
                            y: .value("Accuracy", pt.score)
                        )
                        .symbolSize(selectedSessionIndex == pt.index ? 64 : 28)
                        .foregroundStyle(palette.primaryAccent)
                    }

                    RuleMark(y: .value("Mastery", 90))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(palette.textTertiary)

                    if let selectedPoint {
                        RuleMark(x: .value("Session", selectedPoint.index))
                            .foregroundStyle(palette.primaryAccent.opacity(0.28))
                            .lineStyle(StrokeStyle(lineWidth: 1.5))
                            .annotation(
                                position: .top,
                                alignment: .center,
                                spacing: 6,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                            ) {
                                Text("\(selectedPoint.poseName) · \(selectedPoint.score)%")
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
                .chartXScale(domain: 0.6...(Double(max(2, points.count)) + 0.4))
                .chartYScale(domain: 0...100)
                .chartXSelection(value: $selectedSessionIndex)
                .onChange(of: selectedSessionIndex) { oldValue, newValue in
                    if newValue != nil, newValue != oldValue {
                        HapticsManager.shared.playSelection()
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 50, 100]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.75, dash: [4, 4])).foregroundStyle(palette.border)
                        AxisValueLabel {
                            if let v = value.as(Int.self) {
                                Text("\(v)%")
                                    .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }
                }
                .chartXAxis(.hidden)
                .frame(height: 155)
                .padding(.top, 4)
                .accessibilityLabel("Pose accuracy trend chart")
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func accuracyHistorySection(palette: SanctuaryPalette) -> some View {
        let recent = Array(aiSessions.suffix(5).reversed())

        return VStack(alignment: .leading, spacing: 14) {
            Text("Accuracy History")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.textPrimary)

            VStack(spacing: 12) {
                ForEach(recent) { session in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.poseKey.map { YogaLibrary.displayName(forKey: $0) } ?? L("General session"))
                                .font(SanctuaryFont.roundedTitle(15))
                                .foregroundStyle(palette.textPrimary)

                            Text(session.date.formatted(date: .abbreviated, time: .shortened))
                                .font(SanctuaryFont.roundedBody(12))
                                .foregroundStyle(palette.textSecondary)
                        }

                        Spacer()

                        if let accuracy = session.accuracy {
                            let badgeColor: Color = accuracy >= 0.8 ? palette.primaryAccent : (accuracy >= 0.6 ? palette.accentGold : palette.streakFlame)
                            Text("\(Int((accuracy * 100).rounded()))%")
                                .font(SanctuaryFont.roundedMetric(16))
                                .foregroundStyle(badgeColor)
                        }
                    }
                    .padding(.vertical, 4)

                    if session.id != recent.last?.id {
                        Divider().overlay(palette.border)
                    }
                }
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct AICalibrationGuideCard: View {
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Calibration Guide")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.textPrimary)

            VStack(alignment: .leading, spacing: 14) {
                TipRow(
                    icon: "arrow.left.and.right.righttriangle.left.righttriangle.right",
                    color: palette.primaryAccent,
                    title: "2 Meters Distance",
                    desc: "Place your device 2 meters away. Your entire body from head to toe must be visible to the camera.",
                    palette: palette
                )

                Divider().overlay(palette.border)

                TipRow(
                    icon: "sun.max.fill",
                    color: palette.accentGold,
                    title: "Good Lighting",
                    desc: "Make sure you face the light source. Avoid having bright windows directly behind you.",
                    palette: palette
                )

                Divider().overlay(palette.border)

                TipRow(
                    icon: "tshirt.fill",
                    color: palette.breathTeal,
                    title: "Form-Fitting Attire",
                    desc: "Wear fitting activewear so that key joints can be accurately tracked by the model.",
                    palette: palette
                )

                Divider().overlay(palette.border)

                TipRow(
                    icon: "person.and.arrow.left.and.right",
                    color: palette.calmIndigo,
                    title: "Silhouette Match",
                    desc: "Align your body positions as closely as possible to the green guide overlays on the screen.",
                    palette: palette
                )
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct TipRow: View {
    let icon: String
    let color: Color
    let title: LocalizedStringKey
    let desc: LocalizedStringKey
    let palette: SanctuaryPalette

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 24, alignment: .center)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                Text(desc)
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .lineSpacing(2)
            }
        }
    }
}

#Preview {
    AIDetailView()
        .environment(AppState())
        .environment(ThemeManager.shared)
}
