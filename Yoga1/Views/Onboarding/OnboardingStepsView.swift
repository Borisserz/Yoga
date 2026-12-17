internal import SwiftUI

struct OnboardingStepViews: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let step: Int
    @Binding var experienceLevel: String
    @Binding var mainGoal: String
    @Binding var focusAreas: Set<String>
    @Binding var weeklyTarget: Int
    @Binding var preferredTime: String
    @Binding var sessionLength: Int
    @Binding var nameInput: String
    @Binding var selectedAvatarIndex: Int
    let generatingProgress: Double
    let generatingStatusIndex: Int

    private let levels = ["onb.level.beginner", "onb.level.intermediate", "onb.level.advanced"]
    private let goals = ["onb.goal.flexibility", "onb.goal.strength", "onb.goal.calm"]
    private let focusOptions = [
        "onb.focus.back", "onb.focus.hips", "onb.focus.shoulders",
        "onb.focus.stress", "onb.focus.sleep", "onb.focus.balance"
    ]
    private let times = ["onb.time.morning", "onb.time.afternoon", "onb.time.evening"]

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        switch step {
        case 0: welcome(palette: palette)
        case 1: levelStep
        case 2: goalStep(palette: palette)
        case 3: focusStep
        case 4: OnboardingCadenceStepView(weeklyTarget: $weeklyTarget)
        case 5: timeStep
        case 6: OnboardingLengthStepView(sessionLength: $sessionLength)
        case 7: OnboardingProfileStepView(nameInput: $nameInput, selectedAvatarIndex: $selectedAvatarIndex)
        case 8: OnboardingGeneratingStepView(progress: generatingProgress, statusIndex: generatingStatusIndex)
        default:
            OnboardingSummaryStepView(
                mainGoal: mainGoal, experienceLevel: experienceLevel,
                focusAreas: focusAreas, weeklyTarget: weeklyTarget, sessionLength: sessionLength
            )
        }
    }
    private func welcome(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 24) {
            OnboardingHeroArtwork(assetName: "onb_welcome", fallbackSymbol: "figure.yoga", palette: palette, size: 156).padding(.bottom, 4)
            Text("Welcome to Yoga Coach & relax").font(SanctuaryFont.serifDisplay(30)).foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center).minimumScaleFactor(0.85)
            Text("Let's tailor a practice that fits you.")
                .font(SanctuaryFont.roundedBody(16))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
    }
    private var levelStep: some View {
        StepScaffold(title: "Your level?", headerIcon: AnyView(LevelIndicatorView())) {
            VStack(spacing: 12) {
                ForEach(levels, id: \.self) { level in
                    SelectRow(title: L(level), icon: iconForLevel(level), selected: experienceLevel == level) { experienceLevel = level }
                }
            }
        }
    }
    private func goalStep(palette: SanctuaryPalette) -> some View {
        let header: AnyView = BundledAssetRegistry.hasImage(named: "onb_goal")
            ? AnyView(OnboardingHeroArtwork(assetName: "onb_goal", fallbackSymbol: "target", palette: palette, size: 112))
            : AnyView(GoalIndicatorView())
        return StepScaffold(title: "Main goal?", headerIcon: header) {
            VStack(spacing: 12) {
                ForEach(goals, id: \.self) { goal in
                    SelectRow(title: L(goal), icon: iconForGoal(goal), selected: mainGoal == goal) { mainGoal = goal }
                }
            }
        }
    }

    private var focusStep: some View {
        StepScaffold(title: "What needs love?", subtitle: "Pick any — or none.", headerIcon: AnyView(FocusIndicatorView())) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(focusOptions, id: \.self) { focus in
                    SelectChip(title: L(focus), icon: iconForFocus(focus), selected: focusAreas.contains(focus)) {
                        if focusAreas.contains(focus) { focusAreas.remove(focus) } else { focusAreas.insert(focus) }
                    }
                }
            }
        }
    }

    private var timeStep: some View {
        StepScaffold(title: "When do you practice?", headerIcon: AnyView(TimeIndicatorView())) {
            VStack(spacing: 12) {
                ForEach(times, id: \.self) { time in
                    SelectRow(title: L(time), selected: preferredTime == time) { preferredTime = time }
                }
            }
        }
    }

    private func iconForLevel(_ level: String) -> String {
        switch level {
        case "onb.level.beginner": return "leaf.fill"
        case "onb.level.intermediate": return "bolt.fill"
        default: return "flame.fill"
        }
    }
    private func iconForGoal(_ goal: String) -> String {
        switch goal {
        case "onb.goal.flexibility": return "water.waves"
        case "onb.goal.strength": return "figure.strengthtraining.traditional"
        default: return "brain.headset"
        }
    }
    private func iconForFocus(_ focus: String) -> String {
        switch focus {
        case "onb.focus.back": return "figure.walk"
        case "onb.focus.hips": return "figure.cooldown"
        case "onb.focus.shoulders": return "figure.arms.open"
        case "onb.focus.stress": return "brain"
        case "onb.focus.sleep": return "moon.stars.fill"
        default: return "scalemass.fill"
        }
    }
}

// MARK: - 3D Hero Artwork & Shared Grid

private struct OnboardingHeroArtwork: View {
    let assetName: String
    let fallbackSymbol: String
    let palette: SanctuaryPalette
    var size: CGFloat = 136

    var body: some View {
        if BundledAssetRegistry.hasImage(named: assetName) {
            SanctuaryArtworkPortal(assetName: assetName, size: size, shape: .rounded(size * 0.24), shadowRadius: 14)
        } else {
            ZStack {
                Circle()
                    .fill(RadialGradient(
                        colors: [palette.primaryAccent.opacity(0.26), palette.secondaryAccent.opacity(0.08), .clear],
                        center: .center, startRadius: 8, endRadius: size * 0.56
                    ))
                    .frame(width: size * 1.1, height: size * 1.1)
                Circle().fill(palette.elevatedSurface.opacity(0.85)).frame(width: size * 0.78, height: size * 0.78)
                    .sanctuaryGlass(cornerRadius: size * 0.39)
                Image(systemName: fallbackSymbol).font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [palette.primaryAccent, palette.secondaryAccent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
    }
}

private struct OnboardingGridOption: Identifiable {
    let value: Int
    let icon: String
    let title: String
    let subtitle: String
    var id: Int { value }
}

private struct OnboardingOptionGridView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let options: [OnboardingGridOption]
    @Binding var selection: Int

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeText: Color = palette.isDark ? .black : .white
        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.65)

        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            ForEach(options) { item in
                let isActive = (selection == item.value)
                Button {
                    withAnimation(anim) { selection = item.value }
                    HapticsManager.shared.playLightImpact()
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: item.icon).font(.subheadline.bold())
                                .foregroundStyle(isActive ? activeText : palette.primaryAccent)
                            Spacer()
                            Text("\(item.value)").font(SanctuaryFont.roundedMetric(20))
                        }
                        Text(item.title).font(SanctuaryFont.roundedTitle(13))
                            .lineLimit(1).minimumScaleFactor(0.75)
                        Text(item.subtitle).font(SanctuaryFont.roundedCaption(10))
                            .foregroundStyle(isActive ? activeText.opacity(0.8) : palette.textSecondary)
                            .lineLimit(2).minimumScaleFactor(0.82).multilineTextAlignment(.leading)
                    }
                    .padding(14).frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
                    .background(
                        isActive ? AnyShapeStyle(palette.primaryAccent) : AnyShapeStyle(palette.elevatedSurface.opacity(0.75)),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(isActive ? Color.clear : palette.border, lineWidth: 1))
                    .shadow(color: isActive ? palette.primaryAccent.opacity(0.28) : .clear, radius: 8, y: 4)
                    .foregroundStyle(isActive ? activeText : palette.textPrimary)
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Step Subviews

private struct OnboardingCadenceStepView: View {
    @Binding var weeklyTarget: Int
    private var options: [OnboardingGridOption] {
        [
            OnboardingGridOption(value: 2, icon: "leaf.fill", title: L("Gentle Start"), subtitle: L("Easy entry to build healthy habits")),
            OnboardingGridOption(value: 3, icon: "bolt.fill", title: L("Consistent Flow"), subtitle: L("Optimal balance for habit building")),
            OnboardingGridOption(value: 5, icon: "flame.fill", title: L("Active Practice"), subtitle: L("Deepen strength and flexibility")),
            OnboardingGridOption(value: 7, icon: "sparkles", title: L("Daily Devotion"), subtitle: L("Deep cosmos of daily practice"))
        ]
    }
    var body: some View {
        StepScaffold(title: "How many days a week?", headerIcon: AnyView(CadenceIndicatorView())) {
            OnboardingOptionGridView(options: options, selection: $weeklyTarget)
        }
    }
}

private struct OnboardingLengthStepView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Binding var sessionLength: Int

    private var options: [OnboardingGridOption] {
        [
            OnboardingGridOption(value: 5, icon: "wind", title: L("Quick Release"), subtitle: L("Perfect for busy, demanding days")),
            OnboardingGridOption(value: 10, icon: "figure.yoga", title: L("Standard Flow"), subtitle: L("Your daily focus and body refresh")),
            OnboardingGridOption(value: 15, icon: "sparkles", title: L("Deep Stretch"), subtitle: L("Excellent muscle relief and calm")),
            OnboardingGridOption(value: 20, icon: "brain.headset", title: L("Complete Arc"), subtitle: L("Full session from start to finish"))
        ]
    }
    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        StepScaffold(title: "Session length?", headerIcon: AnyView(LengthIndicatorView())) {
            VStack(spacing: 14) {
                SanctuaryTapeRuler(
                    title: "Session Duration",
                    unit: "min",
                    range: 5...45,
                    step: 1,
                    value: $sessionLength,
                    palette: palette
                )
                OnboardingOptionGridView(options: options, selection: $sessionLength)
            }
        }
    }
}

private struct OnboardingProfileStepView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Binding var nameInput: String
    @Binding var selectedAvatarIndex: Int

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        StepScaffold(
            title: "What should we call you?",
            subtitle: "This name will represent you in the League",
            headerIcon: AnyView(ProfileIndicatorView(avatarIndex: selectedAvatarIndex))
        ) {
            VStack(spacing: 20) {
                TextField("Your name", text: $nameInput)
                    .font(SanctuaryFont.roundedTitle(16)).foregroundStyle(palette.textPrimary)
                    .submitLabel(.done)
                    .onChange(of: nameInput) { _, newValue in
                        if newValue.count > 32 {
                            nameInput = String(newValue.prefix(32))
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .background(palette.elevatedSurface.opacity(0.8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.border, lineWidth: 1.2))
                    .tint(palette.primaryAccent)

                Text("Pick an avatar").font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(avatarPresets) { preset in
                            let isSelected = (selectedAvatarIndex == preset.id)
                            Button {
                                HapticsManager.shared.playLightImpact()
                                selectedAvatarIndex = preset.id
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(LinearGradient(colors: preset.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 42, height: 42)
                                        .shadow(color: isSelected ? (preset.gradient.first?.opacity(0.4) ?? .clear) : .clear, radius: 6)
                                    Image(systemName: preset.iconName).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                                }
                                .overlay(Circle().strokeBorder(palette.primaryAccent, lineWidth: isSelected ? 2.5 : 0))
                                .scaleEffect(isSelected ? 1.12 : 1.0)
                            }
                            .buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 2).padding(.vertical, 4)
                }
            }
        }
    }
}

private struct OnboardingGeneratingStepView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    let progress: Double
    let statusIndex: Int

    private var generatingStatuses: [String] {
        [
            L("Reviewing your experience level..."), L("Matching your focus areas..."),
            L("Picking pose recommendations..."), L("Fitting your weekly schedule..."),
            L("Setting practice goals..."), L("Finishing your plan!")
        ]
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let header: AnyView = BundledAssetRegistry.hasImage(named: "onb_sanctuary")
            ? AnyView(OnboardingHeroArtwork(assetName: "onb_sanctuary", fallbackSymbol: "leaf.fill", palette: palette, size: 112))
            : AnyView(GeneratingIndicatorView(progress: progress))

        StepScaffold(title: "Building your plan...", subtitle: "Matching recommendations to your answers", headerIcon: header) {
            VStack(spacing: 16) {
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border).frame(height: 8)
                    Capsule()
                        .fill(LinearGradient(colors: [palette.primaryAccent, palette.secondaryAccent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 250 * CGFloat(progress), height: 8)
                }.frame(width: 250)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<generatingStatuses.count, id: \.self) { idx in
                        let isDone = (statusIndex > idx)
                        let isCurrent = (statusIndex == idx)
                        HStack(spacing: 10) {
                            if isDone {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.primaryAccent).font(.system(size: 13, weight: .bold))
                            } else if isCurrent {
                                ProgressView().tint(palette.primaryAccent).scaleEffect(0.7).frame(width: 13, height: 13)
                            } else {
                                Circle().stroke(palette.border, lineWidth: 1.5).frame(width: 13, height: 13)
                            }
                            Text(generatingStatuses[idx]).font(SanctuaryFont.roundedCaption(12))
                                .foregroundStyle(isCurrent ? palette.textPrimary : palette.textSecondary.opacity(isDone ? 0.9 : 0.45))
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
            }.frame(height: 200)
        }
    }
}

private struct OnboardingSummaryStepView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    let mainGoal: String
    let experienceLevel: String
    let focusAreas: Set<String>
    let weeklyTarget: Int
    let sessionLength: Int

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        VStack(spacing: 22) {
            OnboardingHeroArtwork(assetName: "onb_ready", fallbackSymbol: "sparkles", palette: palette, size: 120)
            Text("Your plan is ready!").font(SanctuaryFont.serifDisplay(28)).foregroundStyle(palette.textPrimary).multilineTextAlignment(.center)
            VStack(spacing: 10) {
                summaryLine("target", L(mainGoal), palette: palette)
                summaryLine("figure.strengthtraining.traditional", L(experienceLevel), palette: palette)
                if !focusAreas.isEmpty { summaryLine("heart.fill", focusAreas.map { L($0) }.joined(separator: ", "), palette: palette) }
                summaryLine("calendar", weeklyTarget == 7 ? L("Every day") : L("%lld days a week", weeklyTarget), palette: palette)
                summaryLine("clock", L("%lld min", sessionLength), palette: palette)
            }
        }
    }

    private func summaryLine(_ icon: String, _ text: String, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(palette.primaryAccent).frame(width: 24)
            Text(text).font(SanctuaryFont.roundedTitle(14)).foregroundStyle(palette.textPrimary)
            Spacer()
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(palette.elevatedSurface.opacity(0.78), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
    }
}
