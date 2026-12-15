internal import SwiftUI
import SwiftData

enum TodayRoute: Hashable {
    case sanctuary
}

/// The personalized home screen. Surfaces one adaptive "practice for today",
/// the floating 3D Living Sanctuary preview, intensity controls, and progress metrics.
struct TodayView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \CustomFlowModel.createdAt, order: .reverse) private var savedFlows: [CustomFlowModel]

    @State private var animateBackground = false
    @State private var intensityOverride: PracticeIntensity?
    @State private var showSession = false
    @State private var launchedCustomPlan: DailyPlan?
    @State private var showWhy = false
    @State private var showingMinutesDetail = false
    @State private var showingStreakDetail = false
    @State private var showingMoodCheckIn = false
    @State private var showingPracticeBuilder = false
    @State private var navigationPath: [TodayRoute] = []
    @State private var pendingModalTask: Task<Void, Never>?

    init() {}

    private var plan: DailyPlan {
        AdaptivePlanEngine.plan(for: app, intensity: intensityOverride)
    }

    var body: some View {
        let plan = self.plan
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack(path: $navigationPath) {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        greeting(palette: palette)
                        TodayPlanCardView(plan: plan, onStart: { showSession = true }, expandedWhy: $showWhy)
                            .sanctuaryScrollCard()
                        BuildPracticeBentoCard(palette: palette) {
                            HapticsManager.shared.playLightImpact()
                            showingPracticeBuilder = true
                        }
                        .sanctuaryScrollCard()
                        if !savedFlows.isEmpty {
                            SavedFlowsQuickResumeRow(flows: savedFlows) { flow in
                                let customPlan = GeneratedFlowPlan.fromSwiftDataModel(flow).toDailyPlan()
                                guard !customPlan.poses.isEmpty else { return }
                                HapticsManager.shared.playLightImpact()
                                launchedCustomPlan = customPlan
                            }
                            .sanctuaryScrollCard()
                        }
                        SanctuaryPreviewCard(totalXP: app.totalXP)
                            .sanctuaryScrollCard()
                        BentoQuickActionsRow(
                            earnedAchievementsCount: app.earnedAchievements.count,
                            totalAchievementsCount: AchievementDefinition.allAchievements.count
                        )
                        .sanctuaryScrollCard()
                        IntensitySelector3D(selection: $intensityOverride)
                            .sanctuaryScrollCard()
                        ProgressHub3D(
                            weeklyDone: app.sessionsThisWeek,
                            weeklyTarget: app.weeklyTargetDays,
                            weeklyProgress: app.weeklyGoalProgress,
                            level: app.level,
                            xpProgress: app.levelProgress,
                            xpInto: app.xpIntoLevel,
                            xpNext: app.xpForNextLevel
                        )
                        .sanctuaryScrollCard()
                        BentoStatsCard(
                            minutes: app.completedMinutes,
                            streak: app.streakDays,
                            mood: app.mood,
                            onTapMinutes: { showingMinutesDetail = true },
                            onTapStreak: { showingStreakDetail = true },
                            onTapMood: { showingMoodCheckIn = true }
                        )
                        .sanctuaryScrollCard()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Today")
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .sanctuary:
                    SanctuaryView()
                }
            }
        }
        .onAppear {
            animateBackground = !reduceMotion
            applyPendingDeepLink()
        }
        .onChange(of: app.pendingDeepLink) { _, _ in
            applyPendingDeepLink()
        }
        .fullScreenCover(isPresented: $showSession) {
            GuidedSessionView(plan: self.plan)
        }
        .fullScreenCover(item: $launchedCustomPlan) { customPlan in
            GuidedSessionView(plan: customPlan)
        }
        .sheet(isPresented: $showingPracticeBuilder) {
            NavigationStack {
                PracticeBuilderView(showsCloseButton: true)
            }
        }
        .sheet(isPresented: $showingMinutesDetail) {
            MinutesStatsDetailView()
        }
        .sheet(isPresented: $showingStreakDetail) {
            StreakDetailView()
        }
        .sheet(isPresented: $showingMoodCheckIn) {
            MoodCheckInView()
        }
    }

    private func applyPendingDeepLink() {
        guard let link = app.pendingDeepLink else { return }
        switch link {
        case .startToday, .builder, .sanctuary:
            break
        case .breathing, .activePractice:
            return
        }

        let hasActiveModal = showSession
            || launchedCustomPlan != nil
            || showingPracticeBuilder
            || showingMinutesDetail
            || showingStreakDetail
            || showingMoodCheckIn

        if !hasActiveModal && ((link == .startToday && showSession)
            || (link == .builder && showingPracticeBuilder)
            || (link == .sanctuary && navigationPath == [.sanctuary])) {
            app.pendingDeepLink = nil
            return
        }

        app.pendingDeepLink = nil
        pendingModalTask?.cancel()
        if hasActiveModal {
            showSession = false
            launchedCustomPlan = nil
            showingPracticeBuilder = false
            showingMinutesDetail = false
            showingStreakDetail = false
            showingMoodCheckIn = false
            pendingModalTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                presentDeepLinkTarget(link)
            }
        } else {
            presentDeepLinkTarget(link)
        }
    }

    private func presentDeepLinkTarget(_ link: YogaDeepLink) {
        switch link {
        case .startToday:
            showSession = true
        case .builder:
            showingPracticeBuilder = true
        case .sanctuary:
            navigationPath = [.sanctuary]
        case .breathing, .activePractice:
            break
        }
    }

    private func greeting(palette: SanctuaryPalette) -> some View {
        let hour = Calendar.current.component(.hour, from: Date())
        let key = hour < 12 ? "Good morning" : (hour < 18 ? "Good afternoon" : "Good evening")
        let iconForeground: Color = palette.isDark ? .black : .white

        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [palette.primaryAccent, palette.primaryAccent.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)
                    .shadow(color: palette.primaryAccent.opacity(0.28), radius: 8)

                Image(systemName: "figure.yoga")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(iconForeground)
            }
            .overlay(alignment: .bottomTrailing) {
                ZStack {
                    Circle()
                        .fill(palette.secondaryAccent)
                        .frame(width: 18, height: 18)
                    Text("\(app.streakDays)")
                        .font(SanctuaryFont.roundedCaption(9))
                        .foregroundStyle(iconForeground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .offset(x: 4, y: 4)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(key))
                    .font(SanctuaryFont.serifTitle(22))
                    .foregroundStyle(palette.textPrimary)
                Text("Here's your practice for today")
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
        }
        .padding(.vertical, 6)
    }
}

private struct BuildPracticeBentoCard: View {
    let palette: SanctuaryPalette
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [palette.primaryAccent.opacity(0.24), palette.secondaryAccent.opacity(0.18)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(palette.primaryAccent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Build Practice")
                        .font(SanctuaryFont.serifTitle(17))
                        .foregroundStyle(palette.textPrimary)
                    Text("Tailor a custom sequence for your mood and time")
                        .font(SanctuaryFont.roundedBody(12))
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryGlass(cornerRadius: 24, tint: palette.primaryAccent.opacity(palette.isDark ? 0.12 : 0.08))
        }
        .buttonStyle(.tactile)
        .accessibilityIdentifier("today.buildPracticeButton")
    }
}

#Preview {
    TodayView()
        .environment(AppState())
        .environment(ThemeManager.shared)
        .environment(YogaAudioEngine.shared)
        .environment(AIProxyService.shared)
        .modelContainer(for: CustomFlowModel.self, inMemory: true)
}
