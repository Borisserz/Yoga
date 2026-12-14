internal import SwiftUI
import SwiftData

struct CourseDayDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager

    @Bindable var day: CourseDay
    @State private var breathingPulse = false
    @State private var showPractice = false

    init(day: CourseDay) {
        self.day = day
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let pose = YogaLibrary.poses.first { $0.key == day.poseName }
        let poseColors = pose?.gradient ?? [palette.primaryAccent, palette.secondaryAccent]
        let accent = poseColors.first ?? palette.primaryAccent

        ZStack {
            SanctuaryBackdropView(animate: false)

            VStack(spacing: 24) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: poseColors, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.14))
                        .frame(width: 200, height: 200)
                        .scaleEffect(breathingPulse && !reduceMotion ? 1.12 : 0.96)
                        .blur(radius: 6)

                    Circle()
                        .stroke(LinearGradient(colors: poseColors, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.3), lineWidth: 1.5)
                        .frame(width: 170, height: 170)
                        .scaleEffect(breathingPulse && !reduceMotion ? 1.08 : 0.98)

                    if let pose {
                        AnimatedPoseView(pose: pose, size: 108)
                            .scaleEffect(breathingPulse && !reduceMotion ? 1.03 : 0.98)
                    } else {
                        Image(systemName: "figure.yoga")
                            .font(.system(size: 76))
                            .foregroundStyle(LinearGradient(colors: poseColors, startPoint: .top, endPoint: .bottom))
                            .scaleEffect(breathingPulse && !reduceMotion ? 1.03 : 0.98)
                    }
                }
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
                        breathingPulse = true
                    }
                }

                VStack(spacing: 8) {
                    Text(L("Day %lld", day.dayNumber))
                        .font(SanctuaryFont.roundedCaption(13))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(accent.opacity(0.15), in: Capsule())

                    Text(YogaLibrary.displayName(forKey: day.poseName))
                        .font(SanctuaryFont.serifDisplay(30))
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)

                    if let pose {
                        Text(pose.sanskrit)
                            .font(.system(.body, design: .serif).italic())
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .padding(.top, 8)

                Spacer()

                VStack(spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("TARGET DURATION")
                                .font(SanctuaryFont.roundedCaption(10))
                                .foregroundStyle(palette.textSecondary)
                            Label("\(day.durationMinutes) Minutes", systemImage: "clock")
                                .font(SanctuaryFont.roundedTitle(15))
                                .foregroundStyle(palette.textPrimary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("DIFFICULTY")
                                .font(SanctuaryFont.roundedCaption(10))
                                .foregroundStyle(palette.textSecondary)
                            Label(poseDifficulty(pose?.level ?? 1), systemImage: "chart.bar.fill")
                                .font(SanctuaryFont.roundedTitle(15))
                                .foregroundStyle(accent)
                        }
                    }

                    if let pose {
                        Divider().overlay(palette.border)

                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("FOCUS CATEGORY")
                                    .font(SanctuaryFont.roundedCaption(10))
                                    .foregroundStyle(palette.textSecondary)
                                Text(poseCategoryName(pose.category))
                                    .font(SanctuaryFont.roundedTitle(15))
                                    .foregroundStyle(palette.textPrimary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("XP REWARD")
                                    .font(SanctuaryFont.roundedCaption(10))
                                    .foregroundStyle(palette.textSecondary)
                                Text("+\(day.durationMinutes * 15) XP")
                                    .font(SanctuaryFont.roundedTitle(15))
                                    .foregroundStyle(palette.secondaryAccent)
                            }
                        }
                    }
                }
                .padding(22)
                .sanctuaryGlass(cornerRadius: 24)
                .padding(.horizontal, 24)

                Spacer()

                if day.isCompleted {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title2)
                        Text("Day Completed")
                            .font(SanctuaryFont.roundedTitle(16))
                    }
                    .foregroundStyle(palette.primaryAccent)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.primaryAccent.opacity(0.35), lineWidth: 1.5))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                } else {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        showPractice = true
                    } label: {
                        Text("Start Practice")
                            .font(SanctuaryFont.roundedTitle(16))
                            .foregroundStyle(palette.isDark ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(palette.primaryAccent, in: Capsule())
                            .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
                    }
                    .buttonStyle(.tactile)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Session Focus")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showPractice) {
            let plan = practicePlan(palette: poseColors)
            GuidedSessionView(plan: plan) { minutes, completedPoses in
                let majority = max(1, (day.durationMinutes + 1) / 2)
                let allPosesHeld = !plan.poses.isEmpty && completedPoses >= plan.poses.count
                guard minutes >= majority || allPosesHeld else { return }
                withAnimation {
                    day.isCompleted = true
                    try? modelContext.save()
                }
                HapticsManager.shared.playSuccess()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    dismiss()
                }
            }
            .environment(app)
        }
    }

    private func practicePlan(palette: [Color]) -> DailyPlan {
        let targetSeconds = max(60, day.durationMinutes * 60)
        var poses: [YogaPose] = []
        if let primary = YogaLibrary.poses.first(where: { $0.key == day.poseName }) {
            poses.append(primary)
        }
        var seconds = poses.reduce(0) { $0 + $1.holdSeconds }
        let pool = YogaLibrary.poses.filter { $0.key != day.poseName }
        var i = 0
        while seconds < targetSeconds && !pool.isEmpty && poses.count < 8 {
            let next = pool[i % pool.count]
            poses.append(next)
            seconds += next.holdSeconds
            i += 1
        }
        if poses.isEmpty, let fallback = YogaLibrary.poses.first {
            poses = [fallback]
            seconds = fallback.holdSeconds
        }
        if seconds < targetSeconds, let last = poses.last {
            let extra = targetSeconds - seconds
            poses[poses.count - 1] = YogaPose(
                key: last.key,
                sanskrit: last.sanskrit,
                level: last.level,
                holdSeconds: last.holdSeconds + extra,
                gradient: last.gradient,
                category: last.category,
                stepCount: last.stepCount
            )
        }
        return DailyPlan(
            title: YogaLibrary.displayName(forKey: day.poseName),
            focusLabel: L("Day %lld", day.dayNumber),
            poses: poses,
            breath: nil,
            totalMinutes: day.durationMinutes,
            rationaleChips: [],
            isEaseBack: false,
            intensity: .balanced,
            gradient: palette
        )
    }

    private func poseDifficulty(_ level: Int) -> String {
        switch level {
        case 3: return "Advanced"
        case 2: return "Intermediate"
        default: return "Beginner"
        }
    }

    private func poseCategoryName(_ category: PoseCategory) -> String {
        switch category {
        case .strength: return "Strength"
        case .flexibility: return "Flexibility"
        case .balance: return "Balance"
        case .restorative: return "Restorative"
        }
    }
}
