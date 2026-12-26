internal import SwiftUI
import SwiftData

struct CourseDayDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager

    @Bindable var day: CourseDay
    let courseTitleKey: String?
    let courseLevel: Int?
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

        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 12) {
                    if let pose {
                        AnimatedPoseView(pose: pose, size: 148)
                    } else {
                        Image(systemName: "figure.yoga")
                            .font(.system(size: 56, weight: .semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 120, height: 120)
                            .background(palette.accentSurface, in: Circle())
                    }

                    Text(L("Day %lld", day.dayNumber))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.primaryAccent)

                    Text(YogaLibrary.displayName(forKey: day.poseName))
                        .font(.title.bold())
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)

                    if let pose {
                        Text(pose.sanskrit)
                            .font(.subheadline.italic())
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)

                if let pose {
                    PoseAudioGuideCard(pose: pose, palette: palette)

                    coursePoseHowToCard(pose: pose, palette: palette)
                }

                VStack(spacing: 0) {
                    LabeledContent("Duration") {
                        Text(L("%lld min", day.durationMinutes))
                            .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.textPrimary)
                    }
                    .padding(16)

                    Divider().overlay(palette.border).padding(.leading, 16)

                    LabeledContent("Level") {
                        Text(poseDifficulty(pose?.level ?? 1))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(palette.primaryAccent)
                    }
                    .padding(16)

                    if let pose {
                        Divider().overlay(palette.border).padding(.leading, 16)

                        LabeledContent("Category") {
                            Text(pose.category.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.textPrimary)
                        }
                        .padding(16)

                        Divider().overlay(palette.border).padding(.leading, 16)

                        LabeledContent("XP") {
                            Text(L("+%lld XP", day.durationMinutes * AppState.xpPerMinute))
                                .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                                .foregroundStyle(palette.primaryAccent)
                        }
                        .padding(16)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .sanctuaryCard(cornerRadius: SanctuaryRadius.card)

                if day.isCompleted {
                    VStack(spacing: 12) {
                        Label("Day Completed", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primaryAccent)

                        Button {
                            HapticsManager.shared.playLightImpact()
                            PoseAudioGuidePlayer.shared.stop()
                            showPractice = true
                        } label: {
                            Text(L("Practice Again"))
                                .font(.headline)
                                .foregroundStyle(palette.onPrimaryAccent)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                                .background(palette.primaryAccent, in: Capsule())
                        }
                        .buttonStyle(.tactile)
                    }
                } else {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        PoseAudioGuidePlayer.shared.stop()
                        showPractice = true
                    } label: {
                        Text("Start Practice")
                            .font(.headline)
                            .foregroundStyle(palette.onPrimaryAccent)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                            .background(palette.primaryAccent, in: Capsule())
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Session Focus")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            PoseAudioGuidePlayer.shared.stop()
        }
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

    private func coursePoseHowToCard(pose: YogaPose, palette: SanctuaryPalette) -> some View {
        let aiData = YogaPoseAIContent.getAnalysis(for: pose.key)

        return VStack(alignment: .leading, spacing: 12) {
            Text("How to Do This Pose")
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)

            Text(aiData.technique)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Divider().overlay(palette.border)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(pose.instructions.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.primaryAccent)
                            .frame(width: 18, alignment: .leading)
                        Text(step)
                            .font(.footnote)
                            .foregroundStyle(palette.textPrimary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func poseDifficulty(_ level: Int) -> String {
        switch level {
        case 3: return L("Advanced")
        case 2: return L("Intermediate")
        default: return L("Beginner")
        }
    }
}
