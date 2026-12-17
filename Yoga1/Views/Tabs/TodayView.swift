internal import SwiftUI
import SwiftData

enum TodayRoute: Hashable {
    case sanctuary
}

private enum TodaySheet: String, Identifiable {
    case practiceBuilder
    case minutesDetail
    case streakDetail
    case moodCheckIn

    var id: String { rawValue }
}

/// The personalized home screen. Surfaces one adaptive "practice for today",
/// the floating 3D Living Sanctuary preview, intensity controls, and progress metrics.
struct TodayView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \CustomFlowModel.createdAt, order: .reverse) private var savedFlows: [CustomFlowModel]

    @State private var animateBackground = false
    @State private var intensityOverride: PracticeIntensity?
    @State private var selectedArchetype: DailyPracticeArchetype?
    @State private var variantOffset = 0
    @State private var currentDay = Calendar.current.startOfDay(for: Date())
    @State private var activeSessionPlan: DailyPlan?
    @State private var activeSheet: TodaySheet?
    @State private var showWhy = false
    @State private var navigationPath: [TodayRoute] = []
    @State private var isRootVisible = true
    @State private var pendingModalTask: Task<Void, Never>?
    @State private var tourManager = YogaSpotlightTourManager.shared
    @Namespace private var transitionNamespace

    init() {}

    private var effectivePlanDate: Date {
        Calendar.current.isDate(Date(), inSameDayAs: currentDay) ? Date() : currentDay
    }

    private var plan: DailyPlan {
        AdaptivePlanEngine.plan(
            for: app,
            intensity: intensityOverride,
            archetypeOverride: selectedArchetype,
            variantOffset: variantOffset,
            date: effectivePlanDate
        )
    }

    var body: some View {
        let plan = self.plan
        let palette = themeManager.palette(for: colorScheme)

        let shouldAnimateBackdrop = animateBackground && isRootVisible && activeSessionPlan == nil && activeSheet == nil && navigationPath.isEmpty

        NavigationStack(path: $navigationPath) {
            ZStack {
                SanctuaryBackdropView(animate: shouldAnimateBackdrop)
                ScrollViewReader { scrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            greeting(palette: palette)
                            VStack(spacing: 10) {
                                IntensitySelector3D(selection: $intensityOverride)
                                    .id("spotlight_daily_plan")
                                    .yogaSpotlightTarget(step: .dailyPlan)
                                TodayPlanCardView(
                                    plan: plan,
                                    onStart: { activeSessionPlan = plan },
                                    expandedWhy: $showWhy,
                                    selectedArchetype: selectedArchetype,
                                    onShuffle: {
                                        HapticsManager.shared.playSelection()
                                        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.8)
                                        withAnimation(anim) {
                                            selectedArchetype = nil
                                            variantOffset += 1
                                        }
                                    },
                                    onSelectArchetype: { arch in
                                        HapticsManager.shared.playSelection()
                                        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.8)
                                        withAnimation(anim) {
                                            selectedArchetype = arch
                                            intensityOverride = arch?.intensity
                                            variantOffset = 0
                                        }
                                    }
                                )
                            }
                            .sanctuaryScrollCard()
                            SanctuaryPreviewCard(totalXP: app.totalXP, transitionNamespace: transitionNamespace)
                                .id("spotlight_sanctuary")
                                .yogaSpotlightTarget(step: .sanctuary)
                                .sanctuaryScrollCard()
                            BentoQuickActionsRow(
                                earnedAchievementsCount: app.earnedAchievements.count,
                                totalAchievementsCount: AchievementDefinition.allAchievements.count
                            )
                            .id("spotlight_mindful_hub")
                            .yogaSpotlightTarget(step: .mindfulHub)
                            .sanctuaryScrollCard()
                            if !savedFlows.isEmpty {
                                SavedFlowsQuickResumeRow(flows: savedFlows) { flow in
                                    let customPlan = GeneratedFlowPlan.fromSwiftDataModel(flow).toDailyPlan()
                                    guard !customPlan.poses.isEmpty else { return }
                                    HapticsManager.shared.playLightImpact()
                                    activeSessionPlan = customPlan
                                }
                                .sanctuaryScrollCard()
                            }
                            BuildPracticeBentoCard(palette: palette) {
                                HapticsManager.shared.playLightImpact()
                                activeSheet = .practiceBuilder
                            }
                            .id("spotlight_flow_builder")
                            .yogaSpotlightTarget(step: .flowBuilder)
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
                                onTapMinutes: { activeSheet = .minutesDetail },
                                onTapStreak: { activeSheet = .streakDetail },
                                onTapMood: { activeSheet = .moodCheckIn }
                            )
                            .sanctuaryScrollCard()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                    }
                    .onChange(of: tourManager.currentStep) { _, step in
                        scrollToSpotlightTarget(step, proxy: scrollProxy)
                    }
                    .onChange(of: tourManager.isTourActive) { _, isActive in
                        guard isActive else { return }
                        scrollToSpotlightTarget(tourManager.currentStep, proxy: scrollProxy)
                    }
                }
            }
            .onAppear { isRootVisible = true }
            .onDisappear { isRootVisible = false }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .sanctuary:
                    SanctuaryView()
                        .navigationTransition(.zoom(sourceID: "sanctuaryHero", in: transitionNamespace))
                }
            }
        }
        .onAppear {
            animateBackground = !reduceMotion
            refreshDayIfNeeded()
            applyPendingDeepLink()
        }
        .onDisappear {
            animateBackground = false
            pendingModalTask?.cancel()
            pendingModalTask = nil
        }
        .onChange(of: intensityOverride) { _, newValue in
            if let selectedArchetype, selectedArchetype.intensity != newValue {
                self.selectedArchetype = nil
            }
            variantOffset = 0
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                refreshDayIfNeeded()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            refreshDayIfNeeded()
        }
        .onChange(of: app.pendingDeepLink) { _, _ in
            applyPendingDeepLink()
        }
        .onChange(of: app.todayRootResetCounter) { _, _ in
            navigationPath = []
            intensityOverride = nil
            selectedArchetype = nil
            variantOffset = 0
            activeSessionPlan = nil
            activeSheet = nil
        }
        .fullScreenCover(item: $activeSessionPlan) { sessionPlan in
            GuidedSessionView(plan: sessionPlan)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .practiceBuilder:
                NavigationStack {
                    PracticeBuilderView(showsCloseButton: true)
                }
            case .minutesDetail:
                MinutesStatsDetailView()
            case .streakDetail:
                StreakDetailView()
            case .moodCheckIn:
                MoodCheckInView()
            }
        }
    }
}

private extension TodayView {
    func refreshDayIfNeeded() {
        let today = Calendar.current.startOfDay(for: Date())
        guard today != currentDay else { return }
        currentDay = today
        selectedArchetype = nil
        variantOffset = 0
    }

    func applyPendingDeepLink() {
        guard let link = app.pendingDeepLink else { return }
        switch link {
        case .startToday, .builder, .sanctuary:
            break
        case .breathing, .activePractice:
            return
        }

        let isAlreadyShowingTarget = (link == .startToday && activeSessionPlan != nil)
            || (link == .builder && activeSheet == .practiceBuilder)
            || (link == .sanctuary && navigationPath == [.sanctuary] && activeSessionPlan == nil && activeSheet == nil)

        if isAlreadyShowingTarget {
            app.pendingDeepLink = nil
            return
        }

        let hasActiveModal = activeSessionPlan != nil || activeSheet != nil

        app.pendingDeepLink = nil
        pendingModalTask?.cancel()
        if hasActiveModal {
            activeSessionPlan = nil
            activeSheet = nil
            pendingModalTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                presentDeepLinkTarget(link)
            }
        } else {
            presentDeepLinkTarget(link)
        }
    }

    func presentDeepLinkTarget(_ link: YogaDeepLink) {
        switch link {
        case .startToday:
            activeSessionPlan = plan
        case .builder:
            activeSheet = .practiceBuilder
        case .sanctuary:
            navigationPath = [.sanctuary]
        case .breathing, .activePractice:
            break
        }
    }

    func scrollToSpotlightTarget(_ step: YogaSpotlightStep, proxy: ScrollViewProxy) {
        guard tourManager.isTourActive, let anchorID = step.scrollAnchorID else { return }
        let anim: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.32)
        withAnimation(anim) {
            proxy.scrollTo(anchorID, anchor: .center)
        }
    }

    func greeting(palette: SanctuaryPalette) -> some View {
        let hour = Calendar.current.component(.hour, from: Date())
        let key = hour < 12 ? "Good morning" : (hour < 18 ? "Good afternoon" : "Good evening")
        let iconForeground: Color = palette.isDark ? .black : .white
        let avatarGrad = LinearGradient(
            colors: [palette.primaryAccent, palette.primaryAccent.opacity(0.75)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        return HStack(spacing: 14) {
            ZStack {
                Circle().fill(avatarGrad).frame(width: 46, height: 46).shadow(color: palette.primaryAccent.opacity(0.28), radius: 8)
                Image(systemName: "figure.yoga").font(.system(size: 20, weight: .semibold)).foregroundStyle(iconForeground)
            }
            .overlay(alignment: .bottomTrailing) {
                if app.streakDays > 0 {
                    ZStack {
                        Circle().fill(palette.accessibleTerracotta).frame(width: 18, height: 18)
                        Text("\(app.streakDays)").font(SanctuaryFont.roundedCaption(9)).foregroundStyle(iconForeground).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .offset(x: 4, y: 4)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(key)).font(SanctuaryFont.serifTitle(22)).foregroundStyle(palette.textPrimary).lineLimit(1).minimumScaleFactor(0.82)
                Text("Here's your practice for today").font(SanctuaryFont.roundedBody(13)).foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: 8)
            Button {
                HapticsManager.shared.playLightImpact()
                activeSheet = .moodCheckIn
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: moodIcon(for: app.moodKey)).font(.system(size: 11, weight: .semibold)).foregroundStyle(palette.primaryAccent)
                    Text(app.mood).font(SanctuaryFont.roundedCaption(12)).foregroundStyle(palette.textPrimary).lineLimit(1).minimumScaleFactor(0.78)
                }
                .padding(.horizontal, 11).frame(minHeight: 36).sanctuaryGlass(cornerRadius: 18, interactive: true).contentShape(Capsule())
            }
            .buttonStyle(.tactile)
        }
        .padding(.vertical, 6)
    }

    func moodIcon(for moodKey: String) -> String {
        switch moodKey {
        case "mood.tired": return "moon.zzz.fill"
        case "mood.focused": return "target"
        case "mood.energized": return "bolt.fill"
        default: return "figure.mind.and.body"
        }
    }
}

private struct BuildPracticeBentoCard: View {
    let palette: SanctuaryPalette
    let onTap: () -> Void

    var body: some View {
        let iconGrad = LinearGradient(
            colors: [palette.primaryAccent.opacity(0.24), palette.secondaryAccent.opacity(0.18)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        Button(action: onTap) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(iconGrad).frame(width: 44, height: 44)
                    Image(systemName: "wand.and.stars").font(.system(size: 18, weight: .bold)).foregroundStyle(palette.primaryAccent)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Build Practice").font(SanctuaryFont.serifTitle(17)).foregroundStyle(palette.textPrimary)
                    Text("Tailor a custom sequence for your mood and time")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2).minimumScaleFactor(0.88).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).sanctuaryCard(cornerRadius: SanctuaryRadius.card, tint: palette.primaryAccent)
        }
        .buttonStyle(.tactile).accessibilityIdentifier("today.buildPracticeButton")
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
