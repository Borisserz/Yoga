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
        default:
            OnboardingSummaryStepView(
                mainGoal: mainGoal, experienceLevel: experienceLevel,
                focusAreas: focusAreas, weeklyTarget: weeklyTarget, sessionLength: sessionLength
            )
        }
    }

    private func welcome(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "figure.yoga")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(palette.primaryAccent)
                .frame(width: 84, height: 84)
                .background(palette.accentSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.top, 20)

            VStack(spacing: 8) {
                Text("Welcome to Yoga Coach & relax")
                    .font(.largeTitle.bold())
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Let's tailor a practice that fits you.")
                    .font(.body)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 18) {
                welcomeFeatureRow(
                    icon: "sun.max.fill",
                    title: "Today's Adaptive Plan",
                    subtitle: "Tailor a custom sequence for your mood and time",
                    palette: palette
                )
                welcomeFeatureRow(
                    icon: "camera.viewfinder",
                    title: "Practice with Camera",
                    subtitle: "Real-time alignment guidance on your device",
                    palette: palette
                )
                welcomeFeatureRow(
                    icon: "wind",
                    title: "Breathing",
                    subtitle: "Calm guided rhythms and mindfulness sessions",
                    palette: palette
                )
            }
            .padding(.top, 12)
        }
    }

    private func welcomeFeatureRow(icon: String, title: LocalizedStringKey, subtitle: LocalizedStringKey, palette: SanctuaryPalette) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(palette.primaryAccent)
                .frame(width: 32)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var levelStep: some View {
        StepScaffold(title: "Your level?", headerIcon: AnyView(LevelIndicatorView())) {
            VStack(spacing: 10) {
                ForEach(levels, id: \.self) { level in
                    SelectRow(title: L(level), icon: iconForLevel(level), selected: experienceLevel == level) { experienceLevel = level }
                }
            }
        }
    }

    private func goalStep(palette: SanctuaryPalette) -> some View {
        StepScaffold(title: "Main goal?", headerIcon: AnyView(GoalIndicatorView())) {
            VStack(spacing: 10) {
                ForEach(goals, id: \.self) { goal in
                    SelectRow(title: L(goal), icon: iconForGoal(goal), selected: mainGoal == goal) { mainGoal = goal }
                }
            }
        }
    }

    private var focusStep: some View {
        StepScaffold(title: "What needs love?", subtitle: "Pick any — or none.", headerIcon: AnyView(FocusIndicatorView())) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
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
            VStack(spacing: 10) {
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
        let anim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)

        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(options) { item in
                let isActive = (selection == item.value)
                Button {
                    withAnimation(anim) { selection = item.value }
                    HapticsManager.shared.playSelection()
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: item.icon)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isActive ? palette.onPrimaryAccent : palette.primaryAccent)
                            Spacer()
                            Text("\(item.value)")
                                .font(SanctuaryFont.roundedMetric(20))
                        }
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(item.subtitle)
                            .font(.caption)
                            .foregroundStyle(isActive ? palette.onPrimaryAccent.opacity(0.82) : palette.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
                    .background(
                        isActive ? palette.primaryAccent : palette.surface,
                        in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous)
                    )
                    .foregroundStyle(isActive ? palette.onPrimaryAccent : palette.textPrimary)
                }
                .buttonStyle(.tactile)
            }
        }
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
            VStack(spacing: 16) {
                SanctuaryTapeRuler(
                    title: "Session Duration",
                    unit: "min",
                    range: 5...45,
                    step: 1,
                    value: $sessionLength,
                    palette: palette
                )
                .padding(14)
                .sanctuaryCard(cornerRadius: SanctuaryRadius.card)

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
            VStack(spacing: 18) {
                TextField("Your name", text: $nameInput)
                    .font(.body)
                    .foregroundStyle(palette.textPrimary)
                    .submitLabel(.done)
                    .onChange(of: nameInput) { _, newValue in
                        if newValue.count > 32 {
                            nameInput = String(newValue.prefix(32))
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 50)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: SanctuaryRadius.card, style: .continuous))
                    .tint(palette.primaryAccent)

                Text("Pick an avatar")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(avatarPresets) { preset in
                            let isSelected = (selectedAvatarIndex == preset.id)
                            Button {
                                HapticsManager.shared.playSelection()
                                selectedAvatarIndex = preset.id
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? palette.primaryAccent : palette.surface)
                                        .frame(width: 48, height: 48)
                                    Image(systemName: preset.iconName)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(isSelected ? palette.onPrimaryAccent : palette.primaryAccent)
                                }
                            }
                            .buttonStyle(.tactile)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }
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
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(palette.primaryAccent)
                .padding(.top, 12)

            Text("Your plan is ready!")
                .font(.largeTitle.bold())
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)

            VStack(spacing: 0) {
                summaryLine("target", L(mainGoal), palette: palette)
                Divider().overlay(palette.border).padding(.leading, 48)
                summaryLine("figure.strengthtraining.traditional", L(experienceLevel), palette: palette)
                if !focusAreas.isEmpty {
                    Divider().overlay(palette.border).padding(.leading, 48)
                    summaryLine("heart.fill", focusAreas.map { L($0) }.joined(separator: ", "), palette: palette)
                }
                Divider().overlay(palette.border).padding(.leading, 48)
                summaryLine("calendar", weeklyTarget == 7 ? L("Every day") : L("%lld days a week", weeklyTarget), palette: palette)
                Divider().overlay(palette.border).padding(.leading, 48)
                summaryLine("clock", L("%lld min", sessionLength), palette: palette)
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
    }

    private func summaryLine(_ icon: String, _ text: String, palette: SanctuaryPalette) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(palette.primaryAccent)
                .frame(width: 24)
            Text(text)
                .font(.body)
                .foregroundStyle(palette.textPrimary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}
