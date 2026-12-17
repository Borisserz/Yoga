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
        let accentColors = ProgramCourseCatalog.paletteFor(course, palette: palette)
        let tint = (accentColors.first ?? palette.primaryAccent).opacity(palette.isDark ? 0.14 : 0.08)

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    heroHeaderPanel(palette: palette, accentColors: accentColors, tint: tint)
                    dayListSection(palette: palette, accentColors: accentColors)
                }
                .padding(.vertical, 16)
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Program Detail")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func heroHeaderPanel(palette: SanctuaryPalette, accentColors: [Color], tint: Color) -> some View {
        let completed = course.days.filter { $0.isCompleted }.count
        let total = course.days.count
        let progress = total > 0 ? Double(completed) / Double(total) : 0.0
        let diffColor = ProgramCourseCatalog.difficultyColor(course.level, palette: palette)

        return VStack(alignment: .leading, spacing: 16) {
            if let coverImage = ProgramCourseCatalog.coverImage(for: course) {
                Image(uiImage: coverImage)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 140)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
            }

            HStack {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: accentColors, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.2))
                        .frame(width: 48, height: 48)
                    Image(systemName: ProgramCourseCatalog.iconFor(course))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(LinearGradient(colors: accentColors, startPoint: .top, endPoint: .bottom))
                }
                Spacer()

                Text(LocalizedStringKey(ProgramCourseCatalog.difficultyLabel(course.level)))
                    .font(SanctuaryFont.roundedCaption(10))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(diffColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(diffColor)
                    .overlay(Capsule().strokeBorder(diffColor.opacity(0.35), lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(ProgramCourseCatalog.localizedTitle(for: course))
                    .font(SanctuaryFont.serifTitle(26))
                    .foregroundStyle(palette.textPrimary)

                Text(ProgramCourseCatalog.localizedDesc(for: course))
                    .font(SanctuaryFont.roundedBody(14))
                    .foregroundStyle(palette.textSecondary)
                    .lineSpacing(4)
            }

            Divider().overlay(palette.border)

            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(palette.border, lineWidth: 5)
                        .frame(width: 46, height: 46)
                    Circle()
                        .trim(from: 0, to: CGFloat(min(max(progress, 0), 1)))
                        .stroke(
                            LinearGradient(colors: accentColors, startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round)
                        )
                        .frame(width: 46, height: 46)
                        .rotationEffect(.degrees(-90))
                    Text(String(format: "%.0f%%", progress * 100))
                        .font(SanctuaryFont.roundedCaption(10).monospacedDigit())
                        .foregroundStyle(palette.textPrimary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(L("course.status.completed"))
                        .font(SanctuaryFont.roundedCaption(10))
                        .foregroundStyle(palette.textSecondary)
                    Text(L("%lld of %lld Days", completed, total))
                        .font(SanctuaryFont.roundedTitle(15))
                        .foregroundStyle(palette.textPrimary)
                }
                Spacer()
            }
        }
        .padding(20)
        .sanctuaryGlass(cornerRadius: 28, tint: tint)
        .padding(.horizontal, 16)
    }

    private func dayListSection(palette: SanctuaryPalette, accentColors: [Color]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Program Days")
                .font(SanctuaryFont.serifTitle(19))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 16)

            VStack(spacing: 12) {
                ForEach(sortedDays) { day in
                    let isUnlocked = checkUnlocked(day: day)
                    if isUnlocked {
                        NavigationLink(
                            destination: CourseDayDetailView(
                                day: day,
                                courseTitleKey: course.title,
                                courseLevel: course.level
                            )
                        ) {
                            DayCard(day: day, isUnlocked: true, accentColors: accentColors, palette: palette)
                        }
                        .buttonStyle(.tactile)
                    } else {
                        DayCard(day: day, isUnlocked: false, accentColors: accentColors, palette: palette)
                    }
                }
            }
            .padding(.horizontal, 16)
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

// MARK: - Day Card Component

private struct DayCard: View {
    let day: CourseDay
    let isUnlocked: Bool
    let accentColors: [Color]
    let palette: SanctuaryPalette

    var body: some View {
        let badgeForeground: Color = palette.isDark ? .black : .white
        let primary = accentColors.first ?? palette.primaryAccent

        HStack(spacing: 16) {
            ZStack(alignment: .bottomTrailing) {
                if let pose = YogaLibrary.poses.first(where: { $0.key == day.poseName }) {
                    AnimatedPoseView(pose: pose, size: 42, animateFrames: false)
                        .opacity(isUnlocked ? 1 : 0.35)
                        .overlay(Circle().strokeBorder(palette.border, lineWidth: 1))
                } else {
                    Circle()
                        .fill(isUnlocked ? primary.opacity(0.16) : palette.elevatedSurface)
                        .frame(width: 42, height: 42)
                    Image(systemName: "figure.yoga")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary.opacity(0.5))
                }

                Text("\(day.dayNumber)")
                    .font(SanctuaryFont.roundedCaption(9))
                    .foregroundStyle(badgeForeground)
                    .frame(width: 17, height: 17)
                    .background(primary, in: Circle())
                    .overlay(Circle().strokeBorder(palette.surface, lineWidth: 1))
                    .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(YogaLibrary.displayName(forKey: day.poseName))
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(isUnlocked ? palette.textPrimary : palette.textSecondary)

                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.system(size: 10))
                    Text(L("%lld min", day.durationMinutes))
                        .font(SanctuaryFont.roundedCaption(11))
                }
                .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            if day.isCompleted {
                ZStack {
                    Circle()
                        .fill(palette.primaryAccent.opacity(0.16))
                        .frame(width: 28, height: 28)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.primaryAccent)
                }
            } else if !isUnlocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary.opacity(0.6))
            } else {
                ZStack {
                    Circle()
                        .fill(primary.opacity(0.18))
                        .frame(width: 28, height: 28)
                    Image(systemName: "play.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(primary)
                        .offset(x: 1)
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.inset)
        .opacity(isUnlocked ? 1.0 : 0.72)
    }
}
