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
    let courseTitleKey: String?
    let courseLevel: Int?
    @State private var breathingPulse = false
    @State private var showPractice = false
    @State private var shouldDismissAfterCover = false

    init(day: CourseDay, courseTitleKey: String? = nil, courseLevel: Int? = nil) {
        self.day = day
        self.courseTitleKey = courseTitleKey
        self.courseLevel = courseLevel
    }

    private var plannedSession: DailyPlan {
        CourseSessionPlanner.buildPlan(for: day, courseTitleKey: courseTitleKey, courseLevel: courseLevel)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let pose = YogaLibrary.poses.first { $0.key == day.poseName }
        let poseColors = pose?.gradient ?? [palette.primaryAccent, palette.secondaryAccent]
        let accent = poseColors.first ?? palette.primaryAccent

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    Spacer(minLength: 8)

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
                            Label(L("%lld min", day.durationMinutes), systemImage: "clock")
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
                                Text(L("+%lld XP", day.durationMinutes * AppState.xpPerMinute))
                                    .font(SanctuaryFont.roundedTitle(15))
                                    .foregroundStyle(palette.secondaryAccent)
                            }
                        }

                        Divider().overlay(palette.border)

                        HStack {
                            Label(L("%lld poses", plannedSession.poses.count), systemImage: "figure.yoga")
                                .font(SanctuaryFont.roundedCaption(12))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            if let breath = plannedSession.breath {
                                Label(breath.title, systemImage: "wind")
                                    .font(SanctuaryFont.roundedCaption(12))
                                    .foregroundStyle(palette.primaryAccent)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                    }
                }
                .padding(22)
                .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
                .padding(.horizontal, 24)

                Spacer(minLength: 8)

                if day.isCompleted {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.title2)
                            Text("Day Completed")
                                .font(SanctuaryFont.roundedTitle(16))
                        }
                        .foregroundStyle(palette.primaryAccent)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.primaryAccent.opacity(0.35), lineWidth: 1.5))

                        Button {
                            HapticsManager.shared.playLightImpact()
                            showPractice = true
                        } label: {
                            Text(L("Practice Again"))
                                .font(SanctuaryFont.roundedTitle(16))
                                .foregroundStyle(palette.isDark ? .black : .white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(palette.primaryAccent, in: Capsule())
                                .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
                        }
                        .buttonStyle(.tactile)
                    }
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
                .padding(.vertical, 12)
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Session Focus")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(
            isPresented: $showPractice,
            onDismiss: {
                if shouldDismissAfterCover {
                    shouldDismissAfterCover = false
                    dismiss()
                }
            },
            content: {
                let plan = plannedSession
                GuidedSessionView(plan: plan) { minutes, completedPoses in
                    let majority = max(1, (day.durationMinutes + 1) / 2)
                    let allPosesHeld = !plan.poses.isEmpty && completedPoses >= plan.poses.count
                    guard minutes >= majority || allPosesHeld else { return }
                    withAnimation {
                        day.isCompleted = true
                        try? modelContext.save()
                    }
                    HapticsManager.shared.playSuccess()
                    shouldDismissAfterCover = true
                }
                .environment(app)
            }
        )
    }

    private func poseDifficulty(_ level: Int) -> String {
        switch level {
        case 3: return L("Advanced")
        case 2: return L("Intermediate")
        default: return L("Beginner")
        }
    }

    private func poseCategoryName(_ category: PoseCategory) -> String {
        category.title
    }
}
