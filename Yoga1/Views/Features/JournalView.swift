internal import SwiftUI
internal import Charts
import SwiftData

struct JournalView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \JournalEntryModel.date, order: .reverse) private var storedJournalEntries: [JournalEntryModel]

    @State private var text = ""
    @State private var animateBackground = false
    @State private var timelineNodePulse = false
    @State private var selectedPose: YogaPose?

    init() {}

    private var entryDateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)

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
                            streakDays: app.streakDays,
                            palette: palette
                        )

                        PoseMasteryCardView(sessions: app.sessions) { pose in
                            selectedPose = pose
                        }

                        SanctuaryQuickLinkCard(totalXP: app.totalXP, palette: palette)

                        ReflectionEditorCard(text: $text, palette: palette) {
                            app.addEntry(text)
                            text = ""
                            HapticsManager.shared.playSuccess()
                        }

                        journalHistorySection(palette: palette)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Progress")
            .sheet(item: $selectedPose) { pose in
                AIPoseGuideView(pose: pose)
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

    let weeklyActivity: [(label: String, minutes: Int)]
    let completedMinutes: Int
    let streakDays: Int
    let palette: SanctuaryPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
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

            Chart(Array(weeklyActivity.enumerated()), id: \.offset) { item in
                BarMark(
                    x: .value("Day", item.element.label),
                    y: .value("Minutes", isChartAnimated ? Double(item.element.minutes) : 0.0)
                )
                .foregroundStyle(
                    LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .bottom, endPoint: .top)
                )
                .cornerRadius(6)
            }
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
            .frame(height: 160)
            .padding(.vertical, 4)
            .onAppear {
                if reduceMotion {
                    isChartAnimated = true
                } else {
                    withAnimation(.spring(response: 0.8, dampingFraction: 0.72).delay(0.15)) {
                        isChartAnimated = true
                    }
                }
            }

            HStack(spacing: 12) {
                StatBadge(title: "Total minutes", value: "\(completedMinutes)", icon: "clock.fill", accent: palette.primaryAccent, palette: palette)
                StatBadge(title: "Streak", value: "\(streakDays)", icon: "flame.fill", accent: palette.secondaryAccent, palette: palette)
            }
        }
        .padding(20)
        .sanctuaryGlass(cornerRadius: 28)
        .card3DTilt(maxTilt: 8.0, cornerRadius: 28.0, specularGlare: true)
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
                if UIImage(named: stage.assetName) != nil {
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
            .sanctuaryGlass(cornerRadius: 24, tint: palette.primaryAccent.opacity(palette.isDark ? 0.14 : 0.08))
            .card3DTilt(maxTilt: 6.0, cornerRadius: 24.0, specularGlare: true)
        }
        .buttonStyle(.plain)
    }
}

private struct ReflectionEditorCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isEditorFocused: Bool
    @State private var editorPulse = false

    @Binding var text: String
    let palette: SanctuaryPalette
    let onSave: () -> Void

    var body: some View {
        let trimmedEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let activeForeground: Color = palette.isDark ? .black : .white

        VStack(alignment: .leading, spacing: 14) {
            Text("Reflect on your practice")
                .font(SanctuaryFont.serifTitle(18))
                .foregroundStyle(palette.textPrimary)

            TextEditor(text: $text)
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
                    isEditorFocused = false
                    onSave()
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
        .sanctuaryGlass(cornerRadius: 26)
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
        .sanctuaryGlass(cornerRadius: 20, tint: accent.opacity(palette.isDark ? 0.12 : 0.07))
        .card3DTilt(maxTilt: 8.0, cornerRadius: 20.0, specularGlare: true)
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
            .sanctuaryGlass(cornerRadius: 22).card3DTilt(maxTilt: 6.0, cornerRadius: 22.0, specularGlare: true)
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
