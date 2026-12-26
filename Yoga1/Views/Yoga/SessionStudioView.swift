internal import SwiftUI

private enum StudioFullScreen: Identifiable {
    case ambient
    case camera(YogaPose)
    case practice(YogaPose)
    case workout(DailyPlan)

    var id: String {
        switch self {
        case .ambient: return "ambient"
        case .camera(let pose): return "camera-\(pose.key)"
        case .practice(let pose): return "practice-\(pose.key)"
        case .workout(let plan): return "workout-\(plan.id.uuidString)"
        }
    }
}

private enum PracticeBrowserMode: String, CaseIterable, Identifiable {
    case workouts
    case poses

    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .workouts: return "Workouts"
        case .poses: return "Poses"
        }
    }
}

/// Native Practice tab featuring curated multi-pose Workouts + full 38-pose studio library.
struct SessionStudioView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var browserMode: PracticeBrowserMode = .workouts
    @State private var selectedLevel = 1
    @State private var selectedCategory: PoseCategory?
    @State private var searchText = ""
    @State private var selectedAIPose: YogaPose?
    @State private var activeFullScreen: StudioFullScreen?
    @State private var pendingFullScreen: StudioFullScreen?
    @State private var showingBreathCoach = false
    @State private var pendingModalTask: Task<Void, Never>?

    init() {}

    var filteredWorkouts: [CuratedYogaWorkout] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return CuratedWorkoutCatalog.all.filter { workout in
            if let category = selectedCategory, workout.category != category { return false }
            guard !query.isEmpty else { return true }
            return workout.title.lowercased().contains(query)
                || workout.subtitle.lowercased().contains(query)
                || workout.focusLabel.lowercased().contains(query)
                || workout.poses.contains(where: { $0.name.lowercased().contains(query) })
        }
    }

    var filteredPoses: [YogaPose] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return YogaLibrary.poses.filter { pose in
            if query.isEmpty {
                guard pose.level == selectedLevel else { return false }
            }
            if let category = selectedCategory, pose.category != category { return false }
            guard !query.isEmpty else { return true }
            return pose.name.lowercased().contains(query)
                || pose.sanskrit.lowercased().contains(query)
                || pose.focus.lowercased().contains(query)
        }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeScape = audioEngine.settings.selectedSoundscape

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Practice Mode", selection: $browserMode) {
                        ForEach(PracticeBrowserMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: browserMode)

                    if browserMode == .poses {
                        Picker("Level", selection: $selectedLevel) {
                            Text("Beginner").tag(1)
                            Text("Intermediate").tag(2)
                            Text("Advanced").tag(3)
                        }
                        .pickerStyle(.segmented)
                        .sensoryFeedback(.selection, trigger: selectedLevel)
                    }

                    CategoryFilterRow(selection: $selectedCategory)

                    if browserMode == .workouts {
                        workoutListSection(palette: palette)
                    } else {
                        poseListSection(palette: palette)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Practice")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: Text(browserMode == .workouts ? "Search workouts or poses" : "Search poses"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        activeFullScreen = .ambient
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        Label("Ambient", systemImage: activeScape.symbolName)
                            .labelStyle(.titleAndIcon)
                            .font(.footnote.weight(.medium))
                    }
                    .tint(palette.primaryAccent)
                }
            }
            .navigationDestination(isPresented: $showingBreathCoach) {
                BreathCoachView()
            }
        }
        .onAppear {
            applyPendingDeepLink()
        }
        .onDisappear {
            pendingModalTask?.cancel()
            pendingModalTask = nil
        }
        .onChange(of: app.pendingDeepLink) { _, _ in
            applyPendingDeepLink()
        }
        .onChange(of: activeFullScreen?.id) { _, newID in
            if newID != nil {
                PoseAudioGuidePlayer.shared.stop()
            }
        }
        .sheet(item: $selectedAIPose, onDismiss: {
            if let pending = pendingFullScreen {
                pendingFullScreen = nil
                activeFullScreen = pending
            }
        }) { pose in
            AIPoseGuideView(pose: pose, onStartCamera: {
                pendingFullScreen = .camera(pose)
            }, onStartPractice: {
                pendingFullScreen = .practice(pose)
            })
        }
        .fullScreenCover(item: $activeFullScreen) { destination in
            switch destination {
            case .ambient:
                AmbientSceneView()
            case .camera(let pose):
                AICameraSessionView(poseKey: pose.key)
            case .practice(let pose):
                StandardPosePracticeView(pose: pose)
            case .workout(let plan):
                GuidedSessionView(plan: plan)
            }
        }
    }

    private func applyPendingDeepLink() {
        guard app.pendingDeepLink == .breathing else { return }
        let hasActiveModal = activeFullScreen != nil || selectedAIPose != nil

        app.pendingDeepLink = nil
        pendingModalTask?.cancel()
        if hasActiveModal {
            activeFullScreen = nil
            pendingFullScreen = nil
            selectedAIPose = nil
            pendingModalTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                showingBreathCoach = true
            }
        } else {
            showingBreathCoach = true
        }
    }

    @ViewBuilder
    private func workoutListSection(palette: SanctuaryPalette) -> some View {
        let workouts = filteredWorkouts
        if workouts.isEmpty {
            ContentUnavailableView.search(text: searchText)
                .padding(.top, 40)
        } else {
            LazyVStack(spacing: 14) {
                ForEach(workouts) { workout in
                    CuratedWorkoutCard(
                        workout: workout,
                        palette: palette,
                        onStart: {
                            HapticsManager.shared.playLightImpact()
                            PoseAudioGuidePlayer.shared.stop()
                            activeFullScreen = .workout(workout.toDailyPlan())
                        },
                        onSelectPose: { pose in
                            HapticsManager.shared.playLightImpact()
                            selectedAIPose = pose
                        }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func poseListSection(palette: SanctuaryPalette) -> some View {
        if filteredPoses.isEmpty {
            ContentUnavailableView.search(text: searchText)
                .padding(.top, 40)
        } else {
            let poses = filteredPoses
            LazyVStack(spacing: 0) {
                ForEach(Array(poses.enumerated()), id: \.element.id) { index, pose in
                    PoseRow(pose: pose, palette: palette) {
                        HapticsManager.shared.playLightImpact()
                        selectedAIPose = pose
                    }

                    if index < poses.count - 1 {
                        Divider()
                            .overlay(palette.border)
                            .padding(.leading, 76)
                    }
                }
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
            .animation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion), value: poses)
        }
    }
}

// MARK: - Category Filter Chips (Clean SF Symbols, Zero Photo Stickers)

private struct CategoryFilterRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: PoseCategory?

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let chipAnim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)

        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                FilterChip(
                    title: L("All"),
                    icon: "square.grid.2x2",
                    isSelected: selection == nil,
                    palette: palette
                ) {
                    withAnimation(chipAnim) {
                        selection = nil
                    }
                }

                ForEach(PoseCategory.allCases) { category in
                    FilterChip(
                        title: category.title,
                        icon: category.icon,
                        isSelected: selection == category,
                        palette: palette
                    ) {
                        withAnimation(chipAnim) {
                            selection = (selection == category) ? nil : category
                        }
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct FilterChip: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.footnote.weight(.medium))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                Capsule().fill(isSelected ? palette.primaryAccent : palette.surface)
            )
            .foregroundStyle(isSelected ? palette.onPrimaryAccent : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}

// MARK: - Grouped Pose Row

private struct PoseRow: View {
    let pose: YogaPose
    let palette: SanctuaryPalette
    let onTap: () -> Void

    var body: some View {
        let howTo = YogaPoseAIContent.getAnalysis(for: pose.key).technique

        HStack(spacing: 10) {
            Button(action: onTap) {
                HStack(spacing: 14) {
                    AnimatedPoseView(pose: pose, size: 52, animateFrames: false)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(pose.name)
                            .font(.headline)
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        HStack(spacing: 5) {
                            Text(pose.sanskrit)
                                .font(.caption.italic())
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(1)

                            Text("·")
                                .foregroundStyle(palette.textTertiary)

                            Text(L("%lld sec", pose.holdSeconds))
                                .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                                .foregroundStyle(palette.primaryAccent)
                                .fixedSize()

                            Text("·")
                                .foregroundStyle(palette.textTertiary)

                            Text(pose.focus)
                                .font(.caption)
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(1)
                        }

                        Text(howTo)
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            PoseInlineAudioButton(pose: pose, palette: palette)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textTertiary)
        }
        .padding(.vertical, 12)
        .padding(.leading, 14)
        .padding(.trailing, 12)
        .frame(minHeight: 82)
    }
}

// MARK: - Curated Multi-Pose Workout Card

private struct CuratedWorkoutCard: View {
    let workout: CuratedYogaWorkout
    let palette: SanctuaryPalette
    let onStart: () -> Void
    let onSelectPose: (YogaPose) -> Void

    var body: some View {
        let poses = workout.poses

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(workout.focusLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(palette.accentSurface, in: Capsule())

                        Text(L("%lld min", workout.minutes))
                            .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.textSecondary)

                        Text("·")
                            .foregroundStyle(palette.textTertiary)

                        Text(L("%lld poses", poses.count))
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }

                    Text(workout.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(palette.textPrimary)

                    Text(workout.subtitle)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                Button(action: onStart) {
                    Text("Start")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.onPrimaryAccent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(palette.primaryAccent, in: Capsule())
                }
                .buttonStyle(.tactile)
            }

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(poses) { pose in
                        Button {
                            onSelectPose(pose)
                        } label: {
                            VStack(spacing: 5) {
                                AnimatedPoseView(pose: pose, size: 60, animateFrames: false)
                                Text(pose.name)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                    .frame(width: 66)
                            }
                        }
                        .buttonStyle(.tactile)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
        .padding(14)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
