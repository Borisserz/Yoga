internal import SwiftUI
import SwiftData

enum TodayRoute: Hashable {
    case sanctuary
    case meditation
    case breathing
    case quests
    case trophyVault
}

private enum TodaySheet: String, Identifiable {
    case practiceBuilder
    case minutesDetail
    case streakDetail
    case moodCheckIn

    var id: String { rawValue }
}

/// First-party Apple-style Today tab with real large navigation title, un-boxed hero plan, and calm vertical rhythm.
struct TodayView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var intensityOverride: PracticeIntensity?
    @State private var selectedArchetype: DailyPracticeArchetype?
    @State private var variantOffset = 0
    @State private var currentDay = Calendar.current.startOfDay(for: Date())
    @State private var activeSessionPlan: DailyPlan?
    @State private var activeSheet: TodaySheet?
    @State private var selectedGuidePose: YogaPose?
    @State private var showWhy = false
    @State private var navigationPath: [TodayRoute] = []
    @State private var pendingModalTask: Task<Void, Never>?
    @State private var tourManager = YogaSpotlightTourManager.shared
    @State private var healthKit = HealthKitManager.shared
    @State private var dismissedReadinessBanner = false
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

    private var greetingKey: String {
        let hour = Calendar.current.component(.hour, from: Date())
        return hour < 12 ? "Good morning" : (hour < 18 ? "Good afternoon" : "Good evening")
    }

    var body: some View {
        let plan = self.plan
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack(path: $navigationPath) {
            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(LocalizedStringKey(greetingKey))
                            .font(.subheadline)
                            .foregroundStyle(palette.textSecondary)
                            .padding(.horizontal, 2)

                        SanctuaryPreviewCard(totalXP: app.totalXP, transitionNamespace: transitionNamespace)
                            .id("spotlight_sanctuary")
                            .yogaSpotlightTarget(step: .sanctuary)

                        BentoQuickActionsRow(
                            earnedAchievementsCount: app.earnedAchievements.count,
                            totalAchievementsCount: AchievementDefinition.allAchievements.count
                        )
                        .id("spotlight_mindful_hub")
                        .yogaSpotlightTarget(step: .mindfulHub)

                        if let readiness = healthKit.readinessSnapshot, !dismissedReadinessBanner {
                            HealthReadinessBanner(
                                snapshot: readiness,
                                currentIntensity: intensityOverride,
                                palette: palette,
                                onApply: {
                                    withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                                        intensityOverride = readiness.recommendedIntensity
                                        selectedArchetype = nil
                                    }
                                    HapticsManager.shared.playSelection()
                                },
                                onDismiss: {
                                    withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                                        dismissedReadinessBanner = true
                                    }
                                }
                            )
                        }

                        VStack(spacing: 12) {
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
                                    let anim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)
                                    withAnimation(anim) {
                                        selectedArchetype = nil
                                        variantOffset += 1
                                    }
                                },
                                onSelectArchetype: { arch in
                                    HapticsManager.shared.playSelection()
                                    let anim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)
                                    withAnimation(anim) {
                                        selectedArchetype = arch
                                        intensityOverride = arch?.intensity
                                        variantOffset = 0
                                    }
                                },
                                onSelectPose: { pose in
                                    HapticsManager.shared.playLightImpact()
                                    selectedGuidePose = pose
                                }
                            )
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            ProgressHub3D(
                                weeklyDone: app.sessionsThisWeek,
                                weeklyTarget: app.weeklyTargetDays,
                                weeklyProgress: app.weeklyGoalProgress,
                                level: app.level,
                                xpProgress: app.levelProgress,
                                xpInto: app.xpIntoLevel,
                                xpNext: app.xpForNextLevel
                            )

                            BentoStatsCard(
                                minutes: app.completedMinutes,
                                streak: app.streakDays,
                                mood: app.mood,
                                onTapMinutes: { activeSheet = .minutesDetail },
                                onTapStreak: { activeSheet = .streakDetail },
                                onTapMood: { activeSheet = .moodCheckIn }
                            )
                        }

                        BuildPracticeRow(palette: palette) {
                            HapticsManager.shared.playLightImpact()
                            activeSheet = .practiceBuilder
                        }
                        .id("spotlight_flow_builder")
                        .yogaSpotlightTarget(step: .flowBuilder)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .background(palette.background.ignoresSafeArea())
                .task {
                    await healthKit.refreshReadiness()
                }
                .onChange(of: tourManager.currentStep) { _, step in
                    scrollToSpotlightTarget(step, proxy: scrollProxy)
                }
                .onChange(of: tourManager.isTourActive) { _, isActive in
                    guard isActive else { return }
                    scrollToSpotlightTarget(tourManager.currentStep, proxy: scrollProxy)
                }
            }
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 8) {
                        CircadianLiveClockPill()

                        Button {
                            HapticsManager.shared.playLightImpact()
                            activeSheet = .moodCheckIn
                        } label: {
                            Image(systemName: moodIcon(for: app.moodKey))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.primaryAccent)
                                .frame(width: 32, height: 32)
                                .background(palette.accentSurface, in: Circle())
                        }
                        .buttonStyle(.tactile)
                        .accessibilityLabel(app.mood)
                    }
                }
            }
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .sanctuary:
                    SanctuaryView()
                        .navigationTransition(.zoom(sourceID: "sanctuaryHero", in: transitionNamespace))
                case .meditation:
                    MeditationLibraryView()
                case .breathing:
                    BreathCoachView()
                case .quests:
                    ChallengeArenaView()
                case .trophyVault:
                    TrophyVaultView()
                }
            }
        }
        .onAppear {
            refreshDayIfNeeded()
            applyPendingDeepLink()
        }
        .onDisappear {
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
            selectedGuidePose = nil
        }
        .fullScreenCover(item: $activeSessionPlan) { sessionPlan in
            GuidedSessionView(plan: sessionPlan)
        }
        .sheet(item: $selectedGuidePose) { pose in
            AIPoseGuideView(pose: pose)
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
        let anim = SanctuaryMotion.resolved(SanctuaryMotion.smooth, reduceMotion: reduceMotion)
        withAnimation(anim) {
            proxy.scrollTo(anchorID, anchor: .center)
        }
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

private struct HealthReadinessBanner: View {
    let snapshot: HealthReadinessSnapshot
    let currentIntensity: PracticeIntensity?
    let palette: SanctuaryPalette
    let onApply: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        let isApplied = (currentIntensity == snapshot.recommendedIntensity)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Label("Apple Health Sync", systemImage: "heart.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)
                Spacer()
                if !snapshot.formattedMetrics.isEmpty {
                    Text(snapshot.formattedMetrics)
                        .font(.system(.caption, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                }
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.textTertiary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss readiness suggestion")
            }

            Text(snapshot.headline)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onApply) {
                Text(isApplied ? L("Applied") : snapshot.recommendedIntensity.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isApplied ? palette.primaryAccent : palette.onPrimaryAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(isApplied ? palette.accentSurface : palette.primaryAccent, in: Capsule())
            }
            .buttonStyle(.tactile)
            .disabled(isApplied)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

private struct BuildPracticeRow: View {
    let palette: SanctuaryPalette
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
                    .frame(width: 28, alignment: .center)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Build Practice")
                        .font(.headline)
                        .foregroundStyle(palette.textPrimary)
                    Text("Tailor a custom sequence for your mood and time")
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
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
