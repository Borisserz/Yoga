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

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    headerSection(palette: palette)
                    heroAccuracyDial(palette: palette)
                    statCardsRow(palette: palette)
                    accuracyTrendSection(palette: palette)
                    calibrationGuideSection(palette: palette)

                    if !aiSessions.isEmpty {
                        accuracyHistorySection(palette: palette)
                    }
                }
                .padding()
            }
        }
        .onAppear {
            let target = Double(app.lastSessionScore) / 100.0
            if reduceMotion {
                ringProgress = target
            } else {
                withAnimation(.easeOut(duration: 1.2)) {
                    ringProgress = target
                }
            }
        }
    }

    private func calibrationGuideSection(palette: SanctuaryPalette) -> some View {
        AICalibrationGuideCard(palette: palette)
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("AI TRACKING")
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.primaryAccent)
                    .tracking(1.5)
                Text("Pose Accuracy")
                    .font(SanctuaryFont.serifTitle(24))
                    .foregroundStyle(palette.textPrimary)
            }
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
        .padding(.top, 8)
    }

    private func heroAccuracyDial(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 12) {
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
                    .trim(from: 0, to: CGFloat(min(1.0, max(0.0, ringProgress))))
                    .stroke(
                        LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .frame(width: 140, height: 140)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10)

                VStack(spacing: 2) {
                    if app.lastSessionScore > 0 {
                        Text("\(Int((ringProgress * 100).rounded()))%")
                            .font(SanctuaryFont.roundedMetric(34))
                            .foregroundStyle(palette.textPrimary)
                        Text("Last Accuracy")
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(palette.textSecondary)
                    } else {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 32))
                            .foregroundStyle(palette.textSecondary.opacity(0.6))
                        Text("No Data")
                            .font(SanctuaryFont.roundedCaption(11))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
            .frame(width: 180, height: 180)

            Text("Pose Accuracy Score")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.textPrimary)
        }
        .padding(.vertical, 8)
    }

    private func statCardsRow(palette: SanctuaryPalette) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("AI Sessions")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
                Text("\(aiSessions.count)")
                    .font(SanctuaryFont.roundedMetric(22))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.inset)

            VStack(alignment: .leading, spacing: 6) {
                Text("Average Score")
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(palette.textSecondary)
                Text(averageScore > 0 ? "\(averageScore)%" : "—")
                    .font(SanctuaryFont.roundedMetric(22))
                    .foregroundStyle(palette.primaryAccent)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.inset)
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
                Image(systemName: "chart.xyaxis.line")
                    .font(.title3)
                    .foregroundStyle(palette.primaryAccent)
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
                        .foregroundStyle(
                            LinearGradient(
                                colors: [palette.primaryAccent.opacity(0.28), palette.primaryAccent.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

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
                        .foregroundStyle(selectedSessionIndex == pt.index ? palette.accentGold : palette.primaryAccent)
                    }

                    RuleMark(y: .value("Mastery", 90))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(palette.accentGold.opacity(0.65))
                        .annotation(position: .top, alignment: .trailing) {
                            if selectedPoint == nil {
                                Text("90%")
                                    .font(SanctuaryFont.roundedCaption(9))
                                    .foregroundStyle(palette.accentGold)
                            }
                        }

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
                                    .background(palette.elevatedSurface.opacity(0.95), in: Capsule())
                                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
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
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(palette.border)
                        AxisValueLabel {
                            if let v = value.as(Int.self) {
                                Text("\(v)%")
                                    .font(SanctuaryFont.roundedCaption(9))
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
        .padding(20)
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
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.poseKey.map { YogaLibrary.displayName(forKey: $0) } ?? L("General session"))
                                .font(SanctuaryFont.roundedTitle(14))
                                .foregroundStyle(palette.textPrimary)

                            Text(session.date.formatted(date: .abbreviated, time: .shortened))
                                .font(SanctuaryFont.roundedBody(11))
                                .foregroundStyle(palette.textSecondary)
                        }

                        Spacer()

                        if let accuracy = session.accuracy {
                            let badgeColor: Color = accuracy >= 0.8 ? palette.primaryAccent : (accuracy >= 0.6 ? palette.secondaryAccent : palette.streakFlame)
                            Text("\(Int((accuracy * 100).rounded()))%")
                                .font(SanctuaryFont.roundedMetric(15))
                                .foregroundStyle(badgeColor)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(badgeColor.opacity(0.14), in: Capsule())
                        }
                    }
                    .padding(.vertical, 6)

                    if session.id != recent.last?.id {
                        Divider().overlay(palette.border)
                    }
                }
            }
        }
        .padding(20)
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
                    color: palette.secondaryAccent,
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
        .padding(20)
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
            ZStack {
                Circle()
                    .fill(color.opacity(0.14))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
            }
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                Text(desc)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
                    .lineSpacing(3)
            }
        }
    }
}

#Preview {
    AIDetailView()
        .environment(AppState())
        .environment(ThemeManager.shared)
}
