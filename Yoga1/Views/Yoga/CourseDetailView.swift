internal import SwiftUI
import SwiftData

struct CourseDetailView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    let course: YogaCourse

    private var sortedDays: [CourseDay] {
        course.days.sorted { $0.dayNumber < $1.dayNumber }
    }

    init(course: YogaCourse) {
        self.course = course
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroHeaderPanel(palette: palette)
                dayListSection(palette: palette)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Program Detail")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func heroHeaderPanel(palette: SanctuaryPalette) -> some View {
        let completed = course.days.count(where: \.isCompleted)
        let total = course.days.count
        let progress = total > 0 ? Double(completed) / Double(total) : 0.0
        let coverShape = RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous)

        return VStack(alignment: .leading, spacing: 14) {
            if let coverImage = ProgramCourseCatalog.coverImage(for: course) {
                Image(uiImage: coverImage)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 148)
                    .frame(maxWidth: .infinity)
                    .clipShape(coverShape)
                    .overlay {
                        coverShape.strokeBorder(
                            palette.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                            lineWidth: 0.75
                        )
                    }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(LocalizedStringKey(ProgramCourseCatalog.difficultyLabel(course.level)))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.primaryAccent)

                Text(ProgramCourseCatalog.localizedTitle(for: course))
                    .font(.title2.bold())
                    .foregroundStyle(palette.textPrimary)

                Text(ProgramCourseCatalog.localizedDesc(for: course))
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineSpacing(3)
            }

            Divider().overlay(palette.border)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(L("%lld of %lld Days", completed, total))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(palette.primaryAccent)
                }

                SanctuaryProgressBar(
                    progress: progress,
                    tint: palette.primaryAccent,
                    trackColor: palette.subtleFill,
                    height: 6
                )
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.hero)
    }

    private func dayListSection(palette: SanctuaryPalette) -> some View {
        let days = sortedDays

        return VStack(alignment: .leading, spacing: 12) {
            Text("Program Days")
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 2)

            LazyVStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    let isUnlocked = checkUnlocked(day: day)
                    if isUnlocked {
                        NavigationLink {
                            CourseDayDetailView(
                                day: day,
                                courseTitleKey: course.title,
                                courseLevel: course.level
                            )
                        } label: {
                            DayRow(day: day, isUnlocked: true, palette: palette)
                        }
                        .buttonStyle(.plain)
                    } else {
                        DayRow(day: day, isUnlocked: false, palette: palette)
                    }

                    if index < days.count - 1 {
                        Divider()
                            .overlay(palette.border)
                            .padding(.leading, 72)
                    }
                }
            }
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
    }

    private func checkUnlocked(day: CourseDay) -> Bool {
        if day.dayNumber == 1 { return true }
        if day.isCompleted { return true }
        if let previousDay = sortedDays.first(where: { $0.dayNumber == day.dayNumber - 1 }) {
            return previousDay.isCompleted
        }
        return false
    }
}

private struct DayRow: View {
    let day: CourseDay
    let isUnlocked: Bool
    let palette: SanctuaryPalette

    var body: some View {
        HStack(spacing: 14) {
            if let pose = YogaLibrary.poses.first(where: { $0.key == day.poseName }) {
                AnimatedPoseView(pose: pose, size: 44, animateFrames: false)
                    .opacity(isUnlocked ? 1.0 : 0.35)
            } else {
                Image(systemName: "figure.yoga")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isUnlocked ? palette.primaryAccent : palette.textTertiary)
                    .frame(width: 44, height: 44)
                    .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("\(L("Day %lld", day.dayNumber)) · \(YogaLibrary.displayName(forKey: day.poseName))")
                    .font(.headline)
                    .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(L("%lld min", day.durationMinutes))
                    .font(.system(.footnote, design: .rounded).weight(.medium).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 8)

            if day.isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(palette.primaryAccent)
            } else if !isUnlocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.textTertiary)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.textTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .opacity(isUnlocked ? 1.0 : 0.65)
    }
}
