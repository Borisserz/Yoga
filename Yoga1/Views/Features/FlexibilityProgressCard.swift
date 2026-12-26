internal import SwiftUI
internal import Charts
import UIKit

/// Private on-device Flexibility Progress Tracker: compares how deeply you stretched
/// earlier vs recently across 7 Days, Month, or Year — with real camera photos, joint angles,
/// accuracy delta, and an interactive Before/After split-curtain comparison sheet.
struct FlexibilityProgressCard: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let sessions: [SessionRecord]
    let onRecordPose: (YogaPose) -> Void

    @State private var store = FlexibilitySnapshotStore.shared
    @State private var selectedTimeframe: FlexibilityTimeframe = .month
    @State private var selectedPoseKey: String = "downward_dog"
    @State private var showingSplitCompare = false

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

            HStack(spacing: 10) {
                Button {
                    HapticsManager.shared.playLightImpact()
                    onRecordPose(activePose)
                } label: {
                    Label("Record Today's Stretch", systemImage: "camera.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.onPrimaryAccent)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)

                if let activeComparison,
                   activeComparison.hasDistinctPair,
                   activeComparison.earlier.snapshot?.imageFilename != nil,
                   activeComparison.recent.snapshot?.imageFilename != nil {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        showingSplitCompare = true
                    } label: {
                        Image(systemName: "rectangle.split.2x1")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 44, height: 44)
                            .background(palette.accentSurface, in: Circle())
                    }
                    .buttonStyle(.tactile)
                    .accessibilityLabel("Compare Before and After")
                }
            }

            Label("Stretch photos stay 100% private on this iPhone", systemImage: "lock.fill")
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
        .sheet(isPresented: $showingSplitCompare) {
            if let activeComparison,
               let earlierSnap = activeComparison.earlier.snapshot,
               let recentSnap = activeComparison.recent.snapshot,
               let beforeImg = store.image(for: earlierSnap),
               let afterImg = store.image(for: recentSnap) {
                FlexibilitySplitCompareSheet(
                    poseName: activePose.name,
                    earlierSample: activeComparison.earlier,
                    recentSample: activeComparison.recent,
                    beforeImage: beforeImg,
                    afterImage: afterImg
                )
            }
        }
    }

    private func headerSection(comparison: FlexibilityComparison?, palette: SanctuaryPalette) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Flexibility Progress")
                    .font(SanctuaryFont.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("Compare how deeply you stretched then vs now")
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
                badge: comparison.hasDistinctPair ? "Earlier" : "Baseline",
                sample: comparison.earlier,
                isRecent: false,
                palette: palette
            )

            if comparison.hasDistinctPair {
                comparisonTile(
                    badge: Calendar.current.isDateInToday(comparison.recent.date) ? "Today" : "Recent",
                    sample: comparison.recent,
                    isRecent: true,
                    palette: palette
                )
            } else {
                VStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(palette.primaryAccent)
                    Text("Record another stretch to see your delta")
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
        let photo: UIImage? = sample.snapshot.flatMap { store.image(for: $0) }

        return VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 118)
                        .clipped()
                } else {
                    ZStack {
                        palette.elevatedSurface
                        AnimatedPoseView(pose: activePose, size: 78, animateFrames: false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 118)
                }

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
            Text("\(selectedTimeframe.title) Trend · \(samples.count) check-ins")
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
                Text("Start your \(activePose.name) baseline")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text("Practice with AI Camera to save your first stretch snapshot and compare depth over 7 days, a month, or a year.")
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

// MARK: - Interactive Before/After Split Curtain Comparison Sheet

private struct FlexibilitySplitCompareSheet: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    let poseName: String
    let earlierSample: FlexibilityTrendSample
    let recentSample: FlexibilityTrendSample
    let beforeImage: UIImage
    let afterImage: UIImage

    @State private var splitRatio: CGFloat = 0.5

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            VStack(spacing: 18) {
                GeometryReader { geo in
                    let width = max(1, geo.size.width)
                    let height = max(1, geo.size.height)
                    let dividerX = width * splitRatio

                    ZStack(alignment: .leading) {
                        Image(uiImage: afterImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: width, height: height)
                            .clipped()

                        Image(uiImage: beforeImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: width, height: height)
                            .clipped()
                            .mask(
                                HStack(spacing: 0) {
                                    Rectangle().frame(width: dividerX)
                                    Spacer(minLength: 0)
                                }
                            )

                        Rectangle()
                            .fill(.white)
                            .frame(width: 2, height: height)
                            .offset(x: dividerX - 1)

                        Circle()
                            .fill(.white)
                            .frame(width: 34, height: 34)
                            .overlay {
                                Image(systemName: "arrow.left.and.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.black)
                            }
                            .offset(x: dividerX - 17, y: 0)
                            .frame(maxHeight: .infinity, alignment: .center)

                        VStack {
                            HStack {
                                compareLabel(
                                    title: "Earlier · \(earlierSample.accuracy)%",
                                    date: earlierSample.date
                                )
                                Spacer()
                                compareLabel(
                                    title: "Recent · \(recentSample.accuracy)%",
                                    date: recentSample.date,
                                    accent: palette.primaryAccent
                                )
                            }
                            .padding(12)
                            Spacer()
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                splitRatio = min(max(value.location.x / width, 0.08), 0.92)
                            }
                    )
                }
                .frame(maxHeight: 480)

                Text("Drag left or right to compare your stretch depth")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle(poseName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(palette.primaryAccent)
                }
            }
        }
    }

    private func compareLabel(title: String, date: Date, accent: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(accent == nil ? .white : .black)
            Text(date.formatted(date: .abbreviated, time: .omitted))
                .font(.caption2)
                .foregroundStyle((accent == nil ? Color.white : Color.black).opacity(0.75))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(accent ?? Color.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
