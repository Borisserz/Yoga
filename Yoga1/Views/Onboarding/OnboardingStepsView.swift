internal import SwiftUI

struct OnboardingStepViews: View {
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
        switch step {
        case 0: welcome
        case 1: levelStep
        case 2: goalStep
        case 3: focusStep
        case 4: OnboardingCadenceStepView(weeklyTarget: $weeklyTarget)
        case 5: timeStep
        case 6: OnboardingLengthStepView(sessionLength: $sessionLength)
        case 7: OnboardingProfileStepView(nameInput: $nameInput, selectedAvatarIndex: $selectedAvatarIndex)
        case 8: OnboardingGeneratingStepView(progress: generatingProgress, statusIndex: generatingStatusIndex)
        default:
            OnboardingSummaryStepView(
                mainGoal: mainGoal,
                experienceLevel: experienceLevel,
                focusAreas: focusAreas,
                weeklyTarget: weeklyTarget,
                sessionLength: sessionLength
            )
        }
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [.mint.opacity(0.25), .clear], center: .center, startRadius: 0, endRadius: 80))
                    .frame(width: 160, height: 160)
                    .blur(radius: 10)
                Circle()
                    .stroke(LinearGradient(colors: [.mint, .teal], startPoint: .top, endPoint: .bottom), lineWidth: 2)
                    .frame(width: 120, height: 120)
                    .opacity(0.3)
                Image(systemName: "figure.yoga")
                    .font(.system(size: 70))
                    .foregroundStyle(LinearGradient(colors: [.mint, .teal], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .mint.opacity(0.4), radius: 15)
            }
            .padding(.bottom, 10)
            Text("Welcome to Yoga Coach & relax")
                .font(.system(.largeTitle, design: .rounded).bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
            Text("Let's tailor a practice that fits you.")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
    }

    private var levelStep: some View {
        StepScaffold(title: "Your level?", headerIcon: AnyView(LevelIndicatorView())) {
            VStack(spacing: 12) {
                ForEach(levels, id: \.self) { level in
                    SelectRow(title: L(level), icon: iconForLevel(level), selected: experienceLevel == level) {
                        experienceLevel = level
                    }
                }
            }
        }
    }

    private var goalStep: some View {
        StepScaffold(title: "Main goal?", headerIcon: AnyView(GoalIndicatorView())) {
            VStack(spacing: 12) {
                ForEach(goals, id: \.self) { goal in
                    SelectRow(title: L(goal), icon: iconForGoal(goal), selected: mainGoal == goal) {
                        mainGoal = goal
                    }
                }
            }
        }
    }

    private var focusStep: some View {
        StepScaffold(title: "What needs love?", subtitle: "Pick any — or none.", headerIcon: AnyView(FocusIndicatorView())) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(focusOptions, id: \.self) { focus in
                    SelectChip(title: L(focus), icon: iconForFocus(focus), selected: focusAreas.contains(focus)) {
                        if focusAreas.contains(focus) {
                            focusAreas.remove(focus)
                        } else {
                            focusAreas.insert(focus)
                        }
                    }
                }
            }
        }
    }

    private var timeStep: some View {
        StepScaffold(title: "When do you practice?", headerIcon: AnyView(TimeIndicatorView())) {
            VStack(spacing: 12) {
                ForEach(times, id: \.self) { time in
                    SelectRow(title: L(time), selected: preferredTime == time) {
                        preferredTime = time
                    }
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

// MARK: - Step Subviews

private struct OnboardingCadenceStepView: View {
    @Binding var weeklyTarget: Int
    private let targets = [2, 3, 5, 7]

    var body: some View {
        StepScaffold(title: "How many days a week?", headerIcon: AnyView(CadenceIndicatorView())) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(targets, id: \.self) { n in
                    let isActive = (weeklyTarget == n)
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                            weeklyTarget = n
                        }
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: iconForCadence(n))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(isActive ? Color.black : Color.mint)
                                Spacer()
                                Text("\(n)")
                                    .font(.system(.title3, design: .rounded).bold().monospacedDigit())
                            }
                            Text(titleForCadence(n))
                                .font(.system(size: 13, weight: .bold))
                                .lineLimit(1)
                            Text(descriptionForCadence(n))
                                .font(.system(size: 10))
                                .foregroundStyle(isActive ? Color.black.opacity(0.7) : Color.white.opacity(0.5))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 104)
                        .background(
                            isActive ? AnyShapeStyle(Color.mint) : AnyShapeStyle(Color.white.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 20)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(isActive ? Color.mint.opacity(0.3) : Color.white.opacity(0.08), lineWidth: 1)
                        )
                        .shadow(color: isActive ? .mint.opacity(0.35) : .clear, radius: 8, y: 4)
                        .foregroundStyle(isActive ? .black : .white)
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func iconForCadence(_ n: Int) -> String {
        switch n {
        case 2: return "leaf.fill"
        case 3: return "bolt.fill"
        case 5: return "flame.fill"
        default: return "sparkles"
        }
    }

    private func titleForCadence(_ n: Int) -> String {
        switch n {
        case 2: return L("Gentle Start")
        case 3: return L("Consistent Flow")
        case 5: return L("Active Practice")
        default: return L("Daily Devotion")
        }
    }

    private func descriptionForCadence(_ n: Int) -> String {
        switch n {
        case 2: return L("Easy entry to build healthy habits")
        case 3: return L("Optimal balance for habit building")
        case 5: return L("Deepen strength and flexibility")
        default: return L("Deep cosmos of daily practice")
        }
    }
}

private struct OnboardingLengthStepView: View {
    @Binding var sessionLength: Int
    private let lengths = [5, 10, 15, 20]

    var body: some View {
        StepScaffold(title: "Session length?", headerIcon: AnyView(LengthIndicatorView())) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(lengths, id: \.self) { mins in
                    let isActive = (sessionLength == mins)
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                            sessionLength = mins
                        }
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: iconForLength(mins))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(isActive ? Color.black : Color.mint)
                                Spacer()
                                Text("\(mins)")
                                    .font(.system(.title3, design: .rounded).bold().monospacedDigit())
                            }
                            Text(titleForLength(mins))
                                .font(.system(size: 13, weight: .bold))
                                .lineLimit(1)
                            Text(descriptionForLength(mins))
                                .font(.system(size: 10))
                                .foregroundStyle(isActive ? Color.black.opacity(0.7) : Color.white.opacity(0.5))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 104)
                        .background(
                            isActive ? AnyShapeStyle(Color.mint) : AnyShapeStyle(Color.white.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 20)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(isActive ? Color.mint.opacity(0.3) : Color.white.opacity(0.08), lineWidth: 1)
                        )
                        .shadow(color: isActive ? .mint.opacity(0.35) : .clear, radius: 8, y: 4)
                        .foregroundStyle(isActive ? .black : .white)
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func iconForLength(_ mins: Int) -> String {
        switch mins {
        case 5: return "wind"
        case 10: return "figure.yoga"
        case 15: return "sparkles"
        default: return "brain.headset"
        }
    }

    private func titleForLength(_ mins: Int) -> String {
        switch mins {
        case 5: return L("Quick Release")
        case 10: return L("Standard Flow")
        case 15: return L("Deep Stretch")
        default: return L("Complete Arc")
        }
    }

    private func descriptionForLength(_ mins: Int) -> String {
        switch mins {
        case 5: return L("Perfect for busy, demanding days")
        case 10: return L("Your daily focus and body refresh")
        case 15: return L("Excellent muscle relief and calm")
        default: return L("Full session from start to finish")
        }
    }
}

private struct OnboardingProfileStepView: View {
    @Binding var nameInput: String
    @Binding var selectedAvatarIndex: Int

    var body: some View {
        StepScaffold(
            title: "What should we call you?",
            subtitle: "This name will represent you in the League",
            headerIcon: AnyView(ProfileIndicatorView(avatarIndex: selectedAvatarIndex))
        ) {
            VStack(spacing: 20) {
                // Name textfield
                TextField("Your name", text: $nameInput)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1.2)
                    )
                    .tint(.mint)
                // Avatar Picker Header
                Text("Pick an avatar")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                // Horizontal scroll — avoids overflow on small phones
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
                                        .fill(
                                            LinearGradient(
                                                colors: preset.gradient,
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 42, height: 42)
                                        .shadow(
                                            color: isSelected ? preset.gradient.first?.opacity(0.4) ?? .clear : .clear,
                                            radius: 6
                                        )
                                    Image(systemName: preset.iconName)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: isSelected ? 2.5 : 0)
                                )
                                .scaleEffect(isSelected ? 1.15 : 1.0)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

private struct OnboardingGeneratingStepView: View {
    let progress: Double
    let statusIndex: Int

    private var generatingStatuses: [String] {
        [
            L("Reviewing your experience level..."),
            L("Matching your focus areas..."),
            L("Picking pose recommendations..."),
            L("Fitting your weekly schedule..."),
            L("Setting practice goals..."),
            L("Finishing your plan!")
        ]
    }

    var body: some View {
        StepScaffold(
            title: "Building your plan...",
            subtitle: "Matching recommendations to your answers",
            headerIcon: AnyView(GeneratingIndicatorView(progress: progress))
        ) {
            VStack(spacing: 16) {
                // Progress Bar
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 8)
                    Capsule()
                        .fill(LinearGradient(colors: [.mint, .teal], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 250 * CGFloat(progress), height: 8)
                        .shadow(color: .mint.opacity(0.4), radius: 4)
                }
                .frame(width: 250)
                // Status Logs
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<generatingStatuses.count, id: \.self) { idx in
                        let isDone = (statusIndex > idx)
                        let isCurrent = (statusIndex == idx)
                        HStack(spacing: 10) {
                            if isDone {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .font(.system(size: 13, weight: .bold))
                            } else if isCurrent {
                                ProgressView()
                                    .tint(.mint)
                                    .scaleEffect(0.7)
                                    .frame(width: 13, height: 13)
                            } else {
                                Circle()
                                    .stroke(Color.white.opacity(0.2), lineWidth: 1.5)
                                    .frame(width: 13, height: 13)
                            }
                            Text(generatingStatuses[idx])
                                .font(.system(size: 11, weight: isCurrent ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isCurrent ? .white : (isDone ? .white.opacity(0.7) : .white.opacity(0.25)))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
            }
            .frame(height: 200)
        }
    }
}

private struct OnboardingSummaryStepView: View {
    let mainGoal: String
    let experienceLevel: String
    let focusAreas: Set<String>
    let weeklyTarget: Int
    let sessionLength: Int

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [.mint.opacity(0.25), .clear], center: .center, startRadius: 0, endRadius: 60))
                    .frame(width: 120, height: 120)
                    .blur(radius: 8)
                Image(systemName: "sparkles")
                    .font(.system(size: 64))
                    .foregroundStyle(LinearGradient(colors: [.yellow, .mint], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .mint.opacity(0.4), radius: 15)
            }
            Text("Your plan is ready!")
                .font(.system(.largeTitle, design: .rounded).bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                summaryLine("target", L(mainGoal))
                summaryLine("figure.strengthtraining.traditional", L(experienceLevel))
                if !focusAreas.isEmpty {
                    summaryLine("heart.fill", focusAreas.map { L($0) }.joined(separator: ", "))
                }
                summaryLine("calendar", weeklyTarget == 7 ? L("Every day") : L("%lld days a week", weeklyTarget))
                summaryLine("clock", L("%lld min", sessionLength))
            }
        }
    }

    private func summaryLine(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.mint)
                .frame(width: 24)
            Text(text)
                .font(.subheadline.bold())
                .foregroundStyle(.white.opacity(0.9))
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}
