internal import SwiftUI

struct SessionStudioView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedLevel = 1
    @State private var selectedCategory: PoseCategory?
    @State private var searchText = ""
    @State private var showAmbient = false
    @State private var animateBackground = false
    @State private var selectedAIPose: YogaPose?
    @State private var activeCameraPose: YogaPose?
    @State private var navigatingPose: YogaPose?
    @State private var showingBreathCoach = false
    @State private var pendingModalTask: Task<Void, Never>?

    init() {}

    var filteredPoses: [YogaPose] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return YogaLibrary.poses.filter { pose in
            guard pose.level == selectedLevel else { return false }
            if let category = selectedCategory, pose.category != category { return false }
            guard !query.isEmpty else { return true }
            return pose.name.lowercased().contains(query)
                || pose.sanskrit.lowercased().contains(query)
                || pose.focus.lowercased().contains(query)
        }
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)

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
        .onChange(of: app.pendingDeepLink) { _, _ in
            applyPendingDeepLink()
        }
        .sheet(isPresented: $showAmbient) {
            AmbientSceneView()
        }
        .sheet(item: $selectedAIPose) { pose in
            AIPoseGuideView(pose: pose, onStartCamera: {
                activeCameraPose = pose
            }, onStartPractice: {
                navigatingPose = pose
            })
        }
        .fullScreenCover(item: $activeCameraPose) { pose in
            AICameraSessionView(poseKey: pose.key)
        }
        .fullScreenCover(item: $navigatingPose) { pose in
            StandardPosePracticeView(pose: pose)
        }
    }

    private func applyPendingDeepLink() {
        guard app.pendingDeepLink == .breathing else { return }
        let hasActiveModal = showAmbient
            || selectedAIPose != nil
            || activeCameraPose != nil
            || navigatingPose != nil

        app.pendingDeepLink = nil
        pendingModalTask?.cancel()
        if hasActiveModal {
            showAmbient = false
            selectedAIPose = nil
            activeCameraPose = nil
            navigatingPose = nil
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
        VStack(alignment: .leading, spacing: 14) {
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
                    showAmbient.toggle()
                    HapticsManager.shared.playLightImpact()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles.tv")
                            .font(.system(size: 12, weight: .bold))
                        Text("Ambient")
                            .font(SanctuaryFont.roundedCaption(12))
                            .minimumScaleFactor(0.8)
                            .lineLimit(1)
                    }
                    .foregroundStyle(palette.isDark ? .black : .white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(palette.primaryAccent, in: Capsule())
                    .shadow(color: palette.primaryAccent.opacity(0.32), radius: 8, y: 3)
                }
                .buttonStyle(.tactile)
            }

            Text("Find balance for your body & mind with AI guidance")
                .font(SanctuaryFont.roundedBody(12))
                .foregroundStyle(.white.opacity(0.84))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .background {
            ZStack {
                if let uiImage = UIImage(named: "studio_hero") {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [palette.primaryAccent, palette.secondaryAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }

                LinearGradient(
                    colors: [
                        Color.black.opacity(palette.isDark ? 0.68 : 0.56),
                        Color.black.opacity(palette.isDark ? 0.42 : 0.34)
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
        .card3DTilt(maxTilt: 6.0, cornerRadius: 24.0, specularGlare: true)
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
                    PoseRow(pose: pose)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            HapticsManager.shared.playLightImpact()
                            selectedAIPose = pose
                        }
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
        .sanctuaryGlass(cornerRadius: 999)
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
                if let category, let uiImage = UIImage(named: "category_\(category.rawValue)") {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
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
            AnimatedPoseView(pose: pose, size: 48)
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
        .sanctuaryGlass(cornerRadius: 20)
        .card3DTilt(maxTilt: 6.0, cornerRadius: 20.0, specularGlare: true)
    }
}
