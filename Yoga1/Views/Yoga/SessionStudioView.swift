internal import SwiftUI

private enum StudioFullScreen: Identifiable {
    case ambient
    case camera(YogaPose)
    case practice(YogaPose)

    var id: String {
        switch self {
        case .ambient: return "ambient"
        case .camera(let pose): return "camera-\(pose.key)"
        case .practice(let pose): return "practice-\(pose.key)"
        }
    }
}

struct SessionStudioView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(YogaAudioEngine.self) private var audioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedLevel = 1
    @State private var selectedCategory: PoseCategory?
    @State private var searchText = ""
    @State private var animateBackground = false
    @State private var isRootVisible = true
    @State private var selectedAIPose: YogaPose?
    @State private var activeFullScreen: StudioFullScreen?
    @State private var pendingFullScreen: StudioFullScreen?
    @State private var showingBreathCoach = false
    @State private var pendingModalTask: Task<Void, Never>?

    init() {}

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

        let shouldAnimateBackdrop = animateBackground && isRootVisible && activeFullScreen == nil && selectedAIPose == nil && !showingBreathCoach

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: shouldAnimateBackdrop)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        studioHeroBanner(palette: palette)
                        CustomSegmentedPicker(selection: $selectedLevel)
                        CategoryFilterRow(selection: $selectedCategory)
                        poseListSection(palette: palette)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .onAppear { isRootVisible = true }
            .onDisappear { isRootVisible = false }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Studio")
            .searchable(text: $searchText, prompt: Text("Search poses"))
            .navigationDestination(isPresented: $showingBreathCoach) {
                BreathCoachView()
            }
        }
        .onAppear {
            animateBackground = !reduceMotion
            applyPendingDeepLink()
        }
        .onDisappear {
            animateBackground = false
            pendingModalTask?.cancel()
            pendingModalTask = nil
        }
        .onChange(of: app.pendingDeepLink) { _, _ in
            applyPendingDeepLink()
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

    private func studioHeroBanner(palette: SanctuaryPalette) -> some View {
        let activeScape = audioEngine.settings.selectedSoundscape
        let activeTheme = SoundscapeVisualTheme.theme(for: activeScape)
        let previewScapes: [YogaSoundscape] = [.templeRain, .cedarForest, .nightCosmos]

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PRACTICE STUDIO")
                        .font(SanctuaryFont.roundedCaption(10))
                        .foregroundStyle(SanctuaryPalette.night.primaryAccent)
                        .tracking(2.2)

                    Text("Space of Flow")
                        .font(SanctuaryFont.serifTitle(25))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    activeFullScreen = .ambient
                    HapticsManager.shared.playLightImpact()
                } label: {
                    HStack(spacing: 6) {
                        HStack(spacing: -6) {
                            ForEach(previewScapes) { scape in
                                let scapeTheme = SoundscapeVisualTheme.theme(for: scape)
                                Image(decorative: scapeTheme.artworkName)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 18, height: 18)
                                    .clipShape(Circle())
                                    .overlay(Circle().strokeBorder(.black.opacity(0.55), lineWidth: 1))
                            }
                        }
                        Text("Ambient")
                            .font(SanctuaryFont.roundedCaption(12))
                            .minimumScaleFactor(0.8)
                            .lineLimit(1)
                    }
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 40)
                    .background(palette.primaryAccent, in: Capsule())
                    .shadow(color: palette.primaryAccent.opacity(0.32), radius: 8, y: 3)
                }
                .buttonStyle(.tactile)
            }

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: activeScape.symbolName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(activeTheme.accent)
                    Text(L(activeScape.titleKey))
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .layoutPriority(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.42), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))

                Text("Find balance for your body & mind with AI guidance")
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .background {
            ZStack {
                Image(decorative: activeTheme.artworkName)
                    .resizable()
                    .scaledToFill()

                LinearGradient(
                    colors: [
                        activeTheme.scrimBottom.opacity(0.74),
                        activeTheme.scrimTop.opacity(0.42)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1.2)
        )
        .shadow(color: Color.black.opacity(palette.isDark ? 0.28 : 0.14), radius: 12, y: 6)
        .padding(.top, 4)
    }

    @ViewBuilder
    private func poseListSection(palette: SanctuaryPalette) -> some View {
        if filteredPoses.isEmpty {
            ContentUnavailableView.search(text: searchText)
                .padding(.top, 40)
                .transition(.opacity)
        } else {
            let listAnim: Animation? = reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.78)
            LazyVStack(spacing: 12) {
                ForEach(filteredPoses) { pose in
                    Button {
                        HapticsManager.shared.playLightImpact()
                        selectedAIPose = pose
                    } label: {
                        PoseRow(pose: pose)
                    }
                    .buttonStyle(.tactile)
                }
            }
            .animation(listAnim, value: filteredPoses)
        }
    }
}

// MARK: - Premium Sliding Segmented Picker

private struct CustomSegmentedPicker: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: Int
    private let options = [(1, "Beginner"), (2, "Intermediate"), (3, "Advanced")]
    @Namespace private var activeSegmentNamespace

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeText: Color = palette.isDark ? .black : .white

        HStack(spacing: 0) {
            ForEach(options, id: \.0) { val, text in
                let isActive = (selection == val)

                Button {
                    let anim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75)
                    withAnimation(anim) {
                        selection = val
                    }
                    HapticsManager.shared.playLightImpact()
                } label: {
                    Text(LocalizedStringKey(text))
                        .font(SanctuaryFont.roundedCaption(13))
                        .foregroundStyle(isActive ? activeText : palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background {
                            if isActive {
                                Capsule()
                                    .fill(palette.primaryAccent)
                                    .matchedGeometryEffect(id: "active_segment_indicator", in: activeSegmentNamespace)
                                    .shadow(color: palette.primaryAccent.opacity(0.30), radius: 8)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .sanctuaryGlass(cornerRadius: 999, interactive: true)
    }
}

// MARK: - Category Filter Chips

private struct CategoryFilterRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: PoseCategory?

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let chipAnim: Animation? = reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.75)

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                FilterChip(
                    title: L("All"),
                    category: nil,
                    tint: palette.primaryAccent,
                    isSelected: selection == nil,
                    palette: palette
                ) {
                    withAnimation(chipAnim) {
                        selection = nil
                    }
                }

                RoundedRectangle(cornerRadius: 1)
                    .fill(palette.border)
                    .frame(width: 1.5, height: 22)
                    .padding(.horizontal, 2)

                ForEach(PoseCategory.allCases) { category in
                    FilterChip(
                        title: category.title,
                        category: category,
                        tint: category.tint,
                        isSelected: selection == category,
                        palette: palette
                    ) {
                        withAnimation(chipAnim) {
                            selection = (selection == category) ? nil : category
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
    }
}

private struct FilterChip: View {
    let title: String
    let category: PoseCategory?
    let tint: Color
    let isSelected: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        let forcesLightText = (tint == .indigo || tint == .purple || tint == .blue)
        let activeText: Color = forcesLightText ? .white : (palette.isDark ? .black : .white)

        Button(action: action) {
            HStack(spacing: 8) {
                if let category, BundledAssetRegistry.hasImage(named: "category_\(category.rawValue)") {
                    Image(decorative: "category_\(category.rawValue)")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 22, height: 22)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 0.8))
                } else if let category {
                    Image(systemName: category.icon)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isSelected ? activeText : tint)
                } else {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isSelected ? activeText : tint)
                }

                Text(title)
                    .font(SanctuaryFont.roundedCaption(12))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(
                    isSelected
                        ? tint.opacity(palette.isDark ? 0.90 : 0.95)
                        : palette.elevatedSurface.opacity(palette.isDark ? 0.60 : 0.85)
                )
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 1)
            )
            .foregroundStyle(isSelected ? activeText : palette.textPrimary)
            .shadow(color: isSelected ? tint.opacity(0.28) : .clear, radius: 8, y: 3)
            .scaleEffect(isSelected ? 1.03 : 1.0)
        }
        .buttonStyle(.tactile)
    }
}

// MARK: - Pose Row

private struct PoseRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let pose: YogaPose

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        HStack(spacing: 12) {
            AnimatedPoseView(pose: pose, size: 48, animateFrames: false)
                .overlay(
                    Circle()
                        .strokeBorder(palette.border, lineWidth: 1)
                )
                .shadow(color: pose.gradient.first?.opacity(0.32) ?? .clear, radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 3) {
                Text(pose.name)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                HStack(spacing: 4) {
                    Text(pose.sanskrit)
                        .font(.system(size: 11, weight: .medium, design: .serif).italic())
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text("•")
                        .font(.system(size: 8))
                        .foregroundStyle(palette.textSecondary.opacity(0.5))

                    Text(L("%lld sec", pose.holdSeconds))
                        .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                        .foregroundStyle(palette.primaryAccent)
                        .fixedSize()

                    Text("•")
                        .font(.system(size: 8))
                        .foregroundStyle(palette.textSecondary.opacity(0.5))

                    Text(pose.focus)
                        .font(SanctuaryFont.roundedCaption(10))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(palette.textSecondary)
                .padding(8)
                .background(palette.elevatedSurface.opacity(0.8), in: Circle())
                .overlay(
                    Circle().strokeBorder(palette.border, lineWidth: 1)
                )
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 12)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}
