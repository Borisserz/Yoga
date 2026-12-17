internal import SwiftUI
import SwiftData

private struct ActiveCustomProgramPractice: Identifiable {
    let id = UUID()
    let plan: DailyPlan
}

struct ProgramsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \YogaCourse.title) private var courses: [YogaCourse]
    @Query(sort: \CustomFlowModel.createdAt, order: .reverse) private var savedFlows: [CustomFlowModel]
    @State private var animateBackground = false
    @State private var activeCustomPractice: ActiveCustomProgramPractice?

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection(palette: palette)

                        NavigationLink {
                            PracticeBuilderView()
                        } label: {
                            CustomBuilderHeroBanner(savedCount: savedFlows.count, palette: palette)
                        }
                        .buttonStyle(.tactile)
                        .sanctuaryScrollCard()

                        if !savedFlows.isEmpty {
                            SavedFlowsQuickStrip(flows: savedFlows, palette: palette) { flow in
                                let customPlan = GeneratedFlowPlan.fromSwiftDataModel(flow).toDailyPlan()
                                guard !customPlan.poses.isEmpty else { return }
                                HapticsManager.shared.playLightImpact()
                                activeCustomPractice = ActiveCustomProgramPractice(plan: customPlan)
                            }
                            .sanctuaryScrollCard()
                        }

                        VStack(spacing: 18) {
                            ForEach(courses) { course in
                                NavigationLink(destination: CourseDetailView(course: course)) {
                                    ProgramCourseCard(course: course, palette: palette)
                                }
                                .buttonStyle(.tactile)
                                .sanctuaryScrollCard()
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Programs")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                animateBackground = !reduceMotion
                ProgramCourseCatalog.migrateLegacyTitlesIfNeeded(courses: courses, context: modelContext)
                ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
                    courses: courses,
                    goalKey: app.onboardingGoalKey,
                    levelKey: app.onboardingLevelKey,
                    context: modelContext
                )
            }
            .onDisappear { animateBackground = false }
            .fullScreenCover(item: $activeCustomPractice) { session in
                GuidedSessionView(plan: session.plan)
            }
        }
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Yoga Journeys")
                .font(SanctuaryFont.serifDisplay(26))
                .foregroundStyle(palette.textPrimary)
            Text("Structured multi-day programs to build consistency, strength, and calm")
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }
}

private struct ProgramCourseCard: View {
    let course: YogaCourse
    let palette: SanctuaryPalette

    var body: some View {
        let accentColors = ProgramCourseCatalog.paletteFor(course, palette: palette)
        let completed = course.days.filter { $0.isCompleted }.count
        let total = course.days.count
        let progress = total > 0 ? Double(completed) / Double(total) : 0.0
        let tint = accentColors.first ?? palette.primaryAccent

        VStack(alignment: .leading, spacing: 14) {
            coverBanner(accentColors: accentColors)
            titleRow(accentColors: accentColors)
            progressSection(completed: completed, total: total, progress: progress, accentColors: accentColors)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero, tint: tint)
    }

    private func coverBanner(accentColors: [Color]) -> some View {
        let coverGradient = LinearGradient(
            colors: accentColors.map { $0.opacity(palette.isDark ? 0.34 : 0.24) },
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let diffColor = ProgramCourseCatalog.difficultyColor(course.level, palette: palette)

        return ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(coverGradient)
                .frame(height: 112)
                .overlay {
                    if let uiImage = ProgramCourseCatalog.coverImage(for: course) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 112)
                            .clipped()
                            .overlay(
                                LinearGradient(
                                    colors: [.clear, Color.black.opacity(palette.isDark ? 0.32 : 0.14)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    } else {
                        ZStack {
                            Circle()
                                .fill(palette.elevatedSurface.opacity(0.6))
                                .frame(width: 68, height: 68)
                            Image(systemName: ProgramCourseCatalog.iconFor(course))
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(LinearGradient(colors: accentColors, startPoint: .top, endPoint: .bottom))
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            Text(LocalizedStringKey(ProgramCourseCatalog.difficultyLabel(course.level)))
                .font(SanctuaryFont.roundedCaption(10))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundStyle(diffColor)
                .background(palette.surface.opacity(palette.isDark ? 0.84 : 0.92), in: Capsule())
                .overlay(Capsule().strokeBorder(diffColor.opacity(0.35), lineWidth: 1))
                .padding(10)
        }
    }

    private func titleRow(accentColors: [Color]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: accentColors.map { $0.opacity(0.20) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 40, height: 40)
                Image(systemName: ProgramCourseCatalog.iconFor(course))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: accentColors, startPoint: .top, endPoint: .bottom))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(ProgramCourseCatalog.localizedTitle(for: course))
                    .font(SanctuaryFont.serifTitle(19))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.leading)

                Text(ProgramCourseCatalog.localizedDesc(for: course))
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.88)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.textSecondary)
                .padding(.top, 4)
        }
    }

    private func progressSection(completed: Int, total: Int, progress: Double, accentColors: [Color]) -> some View {
        let barColor = palette.primaryAccent

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("Completed: %lld of %lld days", completed, total))
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(barColor)
                Spacer()
                Text(String(format: "%.0f%%", progress * 100))
                    .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                    .foregroundStyle(barColor)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border)
                    if progress > 0 {
                        Capsule()
                            .fill(LinearGradient(colors: accentColors, startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(6, geo.size.width * CGFloat(progress)))
                    }
                }
            }
            .frame(height: 6)
            .animation(.easeOut(duration: 0.4), value: progress)
        }
    }
}

private struct CustomBuilderHeroBanner: View {
    let savedCount: Int
    let palette: SanctuaryPalette

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [palette.primaryAccent.opacity(0.28), palette.secondaryAccent.opacity(0.22)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(palette.primaryAccent)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("Custom Practice Builder")
                        .font(SanctuaryFont.serifTitle(18))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                    if savedCount > 0 {
                        Text(L("%lld saved", savedCount))
                            .font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(palette.primaryAccent)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                    }
                }

                Text("Design a flow by goal, focus zones, and time")
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card, elevated: true, tint: palette.primaryAccent)
    }
}

private struct SavedFlowsQuickStrip: View {
    let flows: [CustomFlowModel]
    let palette: SanctuaryPalette
    let onLaunch: (CustomFlowModel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Saved Flows")
                .font(SanctuaryFont.roundedCaption(12))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(flows, id: \.flowId) { flow in
                        Button {
                            onLaunch(flow)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(palette.primaryAccent)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(flow.title)
                                        .font(SanctuaryFont.roundedTitle(13))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text(L("%lld min", flow.totalMinutes))
                                        .font(SanctuaryFont.roundedCaption(10))
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .sanctuaryCard(cornerRadius: SanctuaryRadius.inset, elevated: true)
                        }
                        .buttonStyle(.tactile)
                    }
                }
            }
        }
    }
}

#Preview {
    ProgramsTabView()
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
        .environment(AIProxyService.shared)
        .modelContainer(for: [YogaCourse.self, CustomFlowModel.self], inMemory: true)
}
