internal import SwiftUI
import SwiftData

struct ProgramsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \YogaCourse.title) private var courses: [YogaCourse]
    @State private var animateBackground = false

    init() {}

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ZStack {
                SanctuaryBackdropView(animate: animateBackground)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection(palette: palette)

                        VStack(spacing: 18) {
                            ForEach(courses) { course in
                                NavigationLink(destination: CourseDetailView(course: course)) {
                                    ProgramCourseCard(course: course, palette: palette)
                                }
                                .buttonStyle(.tactile)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .navigationTitle("Programs")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                animateBackground = true
                ProgramCourseCatalog.migrateLegacyTitlesIfNeeded(courses: courses, context: modelContext)
                ProgramCourseCatalog.generateDefaultCoursesIfNeeded(
                    courses: courses,
                    goalKey: app.onboardingGoalKey,
                    levelKey: app.onboardingLevelKey,
                    context: modelContext
                )
            }
        }
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Yoga Journeys")
                .font(SanctuaryFont.serifDisplay(26))
                .foregroundStyle(palette.textPrimary)
            Text("Structured multi-day programs to build consistency, strength, and calm")
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }
}

private struct ProgramCourseCard: View {
    let course: YogaCourse
    let palette: SanctuaryPalette

    var body: some View {
        let accentColors = ProgramCourseCatalog.paletteFor(course, palette: palette)
        let completed = course.days.filter { $0.isCompleted }.count
        let total = course.days.count
        let progress = total > 0 ? Double(completed) / Double(total) : 0.0
        let tint = (accentColors.first ?? palette.primaryAccent).opacity(palette.isDark ? 0.14 : 0.09)

        VStack(alignment: .leading, spacing: 14) {
            coverBanner(accentColors: accentColors)
            titleRow(accentColors: accentColors)
            progressSection(completed: completed, total: total, progress: progress, accentColors: accentColors)
        }
        .padding(16)
        .sanctuaryGlass(cornerRadius: 26, tint: tint)
        .card3DTilt(maxTilt: 7, cornerRadius: 26, specularGlare: true)
    }

    private func coverBanner(accentColors: [Color]) -> some View {
        let coverGradient = LinearGradient(
            colors: accentColors.map { $0.opacity(palette.isDark ? 0.34 : 0.24) },
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let diffColor = ProgramCourseCatalog.difficultyColor(course.level, palette: palette)

        return ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(coverGradient)
                .frame(height: 112)
                .overlay {
                    if let uiImage = ProgramCourseCatalog.coverImage(for: course) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 112)
                            .clipped()
                            .overlay(
                                LinearGradient(
                                    colors: [.clear, Color.black.opacity(palette.isDark ? 0.32 : 0.14)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    } else {
                        ZStack {
                            Circle()
                                .fill(palette.elevatedSurface.opacity(0.6))
                                .frame(width: 68, height: 68)
                            Image(systemName: ProgramCourseCatalog.iconFor(course))
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(LinearGradient(colors: accentColors, startPoint: .top, endPoint: .bottom))
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

            Text(LocalizedStringKey(ProgramCourseCatalog.difficultyLabel(course.level)))
                .font(SanctuaryFont.roundedCaption(10))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundStyle(diffColor)
                .background(palette.surface.opacity(palette.isDark ? 0.84 : 0.92), in: Capsule())
                .overlay(Capsule().strokeBorder(diffColor.opacity(0.35), lineWidth: 1))
                .padding(10)
        }
    }

    private func titleRow(accentColors: [Color]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: accentColors.map { $0.opacity(0.20) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 40, height: 40)
                Image(systemName: ProgramCourseCatalog.iconFor(course))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: accentColors, startPoint: .top, endPoint: .bottom))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(ProgramCourseCatalog.localizedTitle(for: course))
                    .font(SanctuaryFont.serifTitle(19))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.leading)

                Text(ProgramCourseCatalog.localizedDesc(for: course))
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.textSecondary)
                .padding(.top, 4)
        }
    }

    private func progressSection(completed: Int, total: Int, progress: Double, accentColors: [Color]) -> some View {
        let barColor = palette.primaryAccent

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("Completed: %lld of %lld days", completed, total))
                    .font(SanctuaryFont.roundedCaption(11))
                    .foregroundStyle(barColor)
                Spacer()
                Text(String(format: "%.0f%%", progress * 100))
                    .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                    .foregroundStyle(barColor)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.border)
                    Capsule()
                        .fill(LinearGradient(colors: accentColors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, geo.size.width * CGFloat(progress)))
                }
            }
            .frame(height: 6)
        }
    }
}

@MainActor
private enum ProgramCourseCatalog {
    private static let fallbackCopy: [String: (title: String, desc: String)] = [
        "program.flexibility.title": ("Flexibility Journey", "Gentle mobility and lengthening over 14 days."),
        "program.strength.title": ("Core Strength Builder", "Standing and core-focused strength over 14 days."),
        "program.calm.title": ("Calm & Restoration", "Restorative poses to settle the nervous system."),
        "course.adaptive.title.flexibility": ("Adaptive Flexibility", "Personalized daily sessions for mobility."),
        "course.adaptive.title.strength": ("Adaptive Strength", "Personalized daily sessions for strength."),
        "course.adaptive.title.calm": ("Adaptive Calm", "Personalized daily sessions for restoration."),
        "Flexibility Journey": ("Flexibility Journey", "Gentle mobility and lengthening over 14 days."),
        "Core Strength Builder": ("Core Strength Builder", "Standing and core-focused strength over 14 days."),
        "Calm & Restoration": ("Calm & Restoration", "Restorative poses to settle the nervous system.")
    ]

    static func migrateLegacyTitlesIfNeeded(courses: [YogaCourse], context: ModelContext) {
        let legacy: [String: (title: String, desc: String)] = [
            "Flexibility Journey": ("program.flexibility.title", "program.flexibility.desc"),
            "Core Strength Builder": ("program.strength.title", "program.strength.desc"),
            "Calm & Restoration": ("program.calm.title", "program.calm.desc"),
            "Adaptive Flexibility": ("course.adaptive.title.flexibility", "course.adaptive.desc"),
            "Adaptive Strength": ("course.adaptive.title.strength", "course.adaptive.desc"),
            "Adaptive Calm": ("course.adaptive.title.calm", "course.adaptive.desc"),
            "Calm & Restore": ("course.adaptive.title.calm", "course.adaptive.desc"),
            "Strength Builder": ("course.adaptive.title.strength", "course.adaptive.desc")
        ]
        var changed = false
        for course in courses {
            if let mapped = legacy[course.title] {
                course.title = mapped.title
                course.desc = mapped.desc
                changed = true
            }
        }
        if changed { try? context.save() }
    }

    static func generateDefaultCoursesIfNeeded(courses: [YogaCourse], goalKey: String, levelKey: String, context: ModelContext) {
        guard courses.count < 4 else { return }
        generateAdaptiveCourse(courses: courses, goalKey: goalKey, levelKey: levelKey, context: context)
        generatePredefinedCourse(
            courses: courses,
            spec: PredefinedCourseSpec(
                title: "program.flexibility.title",
                desc: "program.flexibility.desc",
                level: 1,
                poses: ["cat_cow", "downward_dog", "cobra", "seated_forward_bend", "seated_twist", "triangle", "pigeon"]
            ),
            context: context
        )
        generatePredefinedCourse(
            courses: courses,
            spec: PredefinedCourseSpec(
                title: "program.strength.title",
                desc: "program.strength.desc",
                level: 2,
                poses: ["warrior_i", "warrior_ii", "utkatasana", "plank", "boat", "half_moon", "bakasana"]
            ),
            context: context
        )
        generatePredefinedCourse(
            courses: courses,
            spec: PredefinedCourseSpec(
                title: "program.calm.title",
                desc: "program.calm.desc",
                level: 1,
                poses: ["balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend"]
            ),
            context: context
        )
    }

    private struct PredefinedCourseSpec {
        let title: String
        let desc: String
        let level: Int
        let poses: [String]
    }

    private static func generateAdaptiveCourse(courses: [YogaCourse], goalKey: String, levelKey: String, context: ModelContext) {
        let adaptiveTitleKey = titleKey(for: goalKey)
        if courses.contains(where: { $0.title == adaptiveTitleKey }) { return }
        let level = experienceLevel(for: levelKey)
        let pool = posePool(for: goalKey, level: level)
        let course = YogaCourse(title: adaptiveTitleKey, desc: "course.adaptive.desc", level: level)
        context.insert(course)
        for dayIndex in 1...30 {
            let day = CourseDay(dayNumber: dayIndex, isCompleted: false, poseName: pool[(dayIndex - 1) % pool.count], durationMinutes: 8 + (dayIndex / 4))
            context.insert(day)
            course.days.append(day)
        }
        try? context.save()
    }

    private static func generatePredefinedCourse(courses: [YogaCourse], spec: PredefinedCourseSpec, context: ModelContext) {
        if courses.contains(where: { $0.title == spec.title }) { return }
        let course = YogaCourse(title: spec.title, desc: spec.desc, level: spec.level)
        context.insert(course)
        for dayIndex in 1...14 {
            let day = CourseDay(
                dayNumber: dayIndex,
                isCompleted: false,
                poseName: spec.poses[(dayIndex - 1) % spec.poses.count],
                durationMinutes: 10 + (dayIndex / 3)
            )
            context.insert(day)
            course.days.append(day)
        }
        try? context.save()
    }

    static func localizedTitle(for course: YogaCourse) -> String {
        let resolved = L(course.title)
        return resolved != course.title ? resolved : (fallbackCopy[course.title]?.title ?? course.title)
    }

    static func localizedDesc(for course: YogaCourse) -> String {
        if course.desc == "course.adaptive.desc" {
            let format = L(course.desc, course.days.count)
            return format != course.desc ? format : "A \(course.days.count)-day path tailored to your goal and level."
        }
        let resolved = L(course.desc)
        return resolved != course.desc ? resolved : (fallbackCopy[course.title]?.desc ?? course.desc)
    }

    static func coverImage(for course: YogaCourse) -> UIImage? {
        let key = course.title.lowercased()
        if key.contains("adaptive") { return UIImage(named: "program_adaptive") }
        if key.contains("flexibility") { return UIImage(named: "program_flexibility") }
        if key.contains("strength") { return UIImage(named: "program_strength") ?? UIImage(named: "category_strength") }
        return UIImage(named: "program_calm") ?? UIImage(named: "category_restorative")
    }

    static func paletteFor(_ course: YogaCourse, palette: SanctuaryPalette) -> [Color] {
        let key = course.title.lowercased()
        if key.contains("flexibility") { return [.orange, .pink] }
        if key.contains("strength") { return [.red, .purple] }
        if key.contains("calm") { return [.indigo, .cyan] }
        return [palette.primaryAccent, palette.secondaryAccent]
    }

    static func iconFor(_ course: YogaCourse) -> String {
        let key = course.title.lowercased()
        if key.contains("flexibility") { return "figure.cooldown" }
        if key.contains("strength") { return "bolt.heart.fill" }
        if key.contains("calm") { return "heart.fill" }
        return "sparkles"
    }

    static func difficultyLabel(_ level: Int) -> String {
        switch level {
        case 3: return "ADVANCED"
        case 2: return "INTERMEDIATE"
        default: return "BEGINNER"
        }
    }

    static func difficultyColor(_ level: Int, palette: SanctuaryPalette) -> Color {
        switch level {
        case 3: return .red
        case 2: return .orange
        default: return palette.primaryAccent
        }
    }

    private static func experienceLevel(for key: String) -> Int {
        switch key {
        case "onb.level.advanced": return 3
        case "onb.level.intermediate": return 2
        default: return 1
        }
    }

    private static func titleKey(for goalKey: String) -> String {
        switch goalKey {
        case "onb.goal.strength": return "course.adaptive.title.strength"
        case "onb.goal.calm": return "course.adaptive.title.calm"
        default: return "course.adaptive.title.flexibility"
        }
    }

    private static func posePool(for goalKey: String, level: Int) -> [String] {
        let available = Set(YogaLibrary.poses(forLevel: level).map { $0.key })
        let emphasis: [String]
        switch goalKey {
        case "onb.goal.strength":
            emphasis = ["plank", "boat", "utkatasana", "warrior_i", "warrior_ii", "half_moon", "bakasana"]
        case "onb.goal.calm":
            emphasis = ["balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend", "cobra"]
        default:
            emphasis = ["downward_dog", "seated_forward_bend", "triangle", "pigeon", "cobra", "seated_twist", "camel"]
        }
        let filtered = emphasis.filter { available.contains($0) }
        return filtered.isEmpty ? Array(available) : filtered
    }
}
