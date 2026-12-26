internal import SwiftUI
import SwiftData

private struct ActiveCustomProgramPractice: Identifiable {
    let id = UUID()
    let plan: DailyPlan
}

private enum ProgramsRoute: Hashable {
    case builder
    case course(YogaCourse)
}

struct ProgramsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \YogaCourse.title) private var courses: [YogaCourse]
    @Query(sort: \CustomFlowModel.createdAt, order: .reverse) private var savedFlows: [CustomFlowModel]
    @State private var activeCustomPractice: ActiveCustomProgramPractice?

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !savedFlows.isEmpty {
                        SavedFlowsQuickStrip(flows: savedFlows, palette: palette) { flow in
                            let customPlan = GeneratedFlowPlan.fromSwiftDataModel(flow).toDailyPlan()
                            guard !customPlan.poses.isEmpty else { return }
                            HapticsManager.shared.playLightImpact()
                            activeCustomPractice = ActiveCustomProgramPractice(plan: customPlan)
                        }
                    }

                    LazyVStack(spacing: 16) {
                        ForEach(courses) { course in
                            NavigationLink(value: ProgramsRoute.course(course)) {
                                ProgramCourseCard(course: course, palette: palette)
                            }
                            .buttonStyle(.tactile)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Programs")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: ProgramsRoute.builder) {
                        Label("Build Practice", systemImage: "wand.and.stars")
                            .labelStyle(.iconOnly)
                            .foregroundStyle(palette.primaryAccent)
                    }
                    .accessibilityLabel("Custom Practice Builder")
                }
            }
            .navigationDestination(for: ProgramsRoute.self) { route in
                switch route {
                case .builder:
                    PracticeBuilderView()
                case .course(let course):
                    CourseDetailView(course: course)
                }
            }
            .onAppear {
                ProgramCourseCatalog.migrateLegacyTitlesIfNeeded(courses: courses, context: modelContext)
                ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
                    courses: courses,
                    goalKey: app.onboardingGoalKey,
                    levelKey: app.onboardingLevelKey,
                    context: modelContext
                )
            }
            .fullScreenCover(item: $activeCustomPractice) { session in
                GuidedSessionView(plan: session.plan)
            }
        }
    }
}

private struct ProgramCourseCard: View {
    let course: YogaCourse
    let palette: SanctuaryPalette

    var body: some View {
        let completed = course.days.count(where: \.isCompleted)
        let total = course.days.count
        let progress = total > 0 ? Double(completed) / Double(total) : 0.0

        VStack(alignment: .leading, spacing: 14) {
            coverBanner
            titleBlock
            progressSection(completed: completed, total: total, progress: progress)
        }
        .padding(14)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }

    private var coverBanner: some View {
        let coverShape = RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous)

        return Group {
            if let uiImage = ProgramCourseCatalog.coverImage(for: course) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 124)
                    .clipped()
            } else {
                ZStack {
                    palette.accentSurface
                    Image(systemName: ProgramCourseCatalog.iconFor(course))
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(palette.primaryAccent)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 124)
            }
        }
        .clipShape(coverShape)
        .overlay {
            coverShape.strokeBorder(
                palette.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                lineWidth: 0.75
            )
        }
    }

    private var titleBlock: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(LocalizedStringKey(ProgramCourseCatalog.difficultyLabel(course.level)))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)

                Text(ProgramCourseCatalog.localizedTitle(for: course))
                    .font(.title3.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.leading)

                Text(ProgramCourseCatalog.localizedDesc(for: course))
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textTertiary)
                .padding(.top, 4)
        }
    }

    private func progressSection(completed: Int, total: Int, progress: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("Completed: %lld of %lld days", completed, total))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.primaryAccent)
            }

            SanctuaryProgressBar(
                progress: progress,
                tint: palette.primaryAccent,
                trackColor: palette.subtleFill,
                height: 5
            )
        }
    }
}

private struct SavedFlowsQuickStrip: View {
    let flows: [CustomFlowModel]
    let palette: SanctuaryPalette
    let onLaunch: (CustomFlowModel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Saved Flows")
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(flows, id: \.flowId) { flow in
                        Button {
                            onLaunch(flow)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.primaryAccent)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(flow.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                    Text(L("%lld min", flow.totalMinutes))
                                        .font(.caption)
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
                        }
                        .buttonStyle(.tactile)
                    }
                }
            }
            .scrollIndicators(.hidden)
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
