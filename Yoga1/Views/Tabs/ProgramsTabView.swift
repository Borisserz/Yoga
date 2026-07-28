internal import SwiftUI
import SwiftData

struct ProgramsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var app
    @Query(sort: \YogaCourse.title) private var courses: [YogaCourse]
    @State private var animateBackground = false

    init() {}

    var body: some View {
        NavigationStack {
            ZStack {
                // Premium background
                Color.black.ignoresSafeArea()
                
                // Soft ambient stardust
                VStack {
                    Circle()
                        .fill(Color.teal.opacity(0.12))
                        .frame(width: 320, height: 320)
                        .blur(radius: 80)
                        .offset(x: -80, y: -100)
                    Spacer()
                    Circle()
                        .fill(Color.purple.opacity(0.1))
                        .frame(width: 300, height: 300)
                        .blur(radius: 70)
                        .offset(x: 80, y: 100)
                }
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // Section Header
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Yoga Journeys")
                                .font(.system(.title2, design: .rounded).bold())
                                .foregroundStyle(.white)
                            Text("Structured multi-day programs to build consistency, strength, and calm")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)

                        // Programs VStack
                        VStack(spacing: 18) {
                            ForEach(courses) { course in
                                NavigationLink(destination: CourseDetailView(course: course)) {
                                    let palette = paletteFor(course)
                                    let completed = course.days.filter { $0.isCompleted }.count
                                    let total = course.days.count
                                    let progress = total > 0 ? Double(completed) / Double(total) : 0.0
                                    
                                    VStack(alignment: .leading, spacing: 16) {
                                        // Header row with Icon, Title, and Difficulty
                                        HStack(alignment: .top, spacing: 14) {
                                            ZStack {
                                                Circle()
                                                    .fill(LinearGradient(colors: palette, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.18))
                                                    .frame(width: 46, height: 46)
                                                Image(systemName: iconFor(course))
                                                    .font(.system(size: 18, weight: .bold))
                                                    .foregroundStyle(LinearGradient(colors: palette, startPoint: .top, endPoint: .bottom))
                                            }
                                            
                                            VStack(alignment: .leading, spacing: 4) {
                                                HStack(alignment: .firstTextBaseline) {
                                                    Text(localizedTitle(for: course))
                                                        .font(.system(size: 17, weight: .bold, design: .rounded))
                                                        .foregroundStyle(.white)
                                                    Spacer()
                                                    
                                                    // Level Badge
                                                    Text(LocalizedStringKey(difficultyLabel(course.level)))
                                                        .font(.system(size: 9, weight: .bold))
                                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                                        .background(difficultyColor(course.level).opacity(0.15), in: Capsule())
                                                        .foregroundStyle(difficultyColor(course.level))
                                                        .overlay(
                                                            Capsule()
                                                                .strokeBorder(difficultyColor(course.level).opacity(0.3), lineWidth: 1)
                                                        )
                                                }
                                                
                                                Text(localizedDesc(for: course))
                                                    .font(.caption)
                                                    .foregroundStyle(.white.opacity(0.6))
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)
                                                    .fixedSize(horizontal: false, vertical: true)
                                            }
                                        }
                                        
                                        // Progress tracking
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack {
                                                Text(L("Completed: %lld of %lld days", completed, total))
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(palette.first ?? .mint)
                                                Spacer()
                                                Text(String(format: "%.0f%%", progress * 100))
                                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                                                    .foregroundStyle(palette.first ?? .mint)
                                            }
                                            
                                            GeometryReader { geo in
                                                ZStack(alignment: .leading) {
                                                    Capsule()
                                                        .fill(Color.white.opacity(0.06))
                                                    Capsule()
                                                        .fill(LinearGradient(colors: palette, startPoint: .leading, endPoint: .trailing))
                                                        .frame(width: geo.size.width * CGFloat(progress))
                                                        .shadow(color: palette.first?.opacity(0.4) ?? .clear, radius: 4)
                                                }
                                            }
                                            .frame(height: 6)
                                        }
                                    }
                                    .padding(20)
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(LinearGradient(colors: palette.map { $0.opacity(0.04) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    )
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 24)
                                            .strokeBorder(
                                                LinearGradient(
                                                    colors: [.white.opacity(0.18), palette.first?.opacity(0.3) ?? .clear, .clear],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                ),
                                                lineWidth: 1.2
                                            )
                                    )
                                    .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
                                }
                                .buttonStyle(.tactile)
                            }
                        }
                        .padding(.horizontal)
                    }
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Programs")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                animateBackground = true
                migrateLegacyCourseTitlesIfNeeded()
                generateAllDefaultCourses()
            }
        }
    }

    // MARK: - Pre-generation

    /// Maps English titles stored by older builds to stable localization keys.
    private func migrateLegacyCourseTitlesIfNeeded() {
        let legacy: [String: (title: String, desc: String)] = [
            "Flexibility Journey": ("program.flexibility.title", "program.flexibility.desc"),
            "Core Strength Builder": ("program.strength.title", "program.strength.desc"),
            "Calm & Restoration": ("program.calm.title", "program.calm.desc"),
            "Adaptive Flexibility": ("course.adaptive.title.flexibility", "course.adaptive.desc"),
            "Adaptive Strength": ("course.adaptive.title.strength", "course.adaptive.desc"),
            "Adaptive Calm": ("course.adaptive.title.calm", "course.adaptive.desc"),
            "Calm & Restore": ("course.adaptive.title.calm", "course.adaptive.desc"),
            "Strength Builder": ("course.adaptive.title.strength", "course.adaptive.desc"),
        ]
        var changed = false
        for course in courses {
            if let mapped = legacy[course.title] {
                course.title = mapped.title
                course.desc = mapped.desc
                changed = true
            }
        }
        if changed {
            try? modelContext.save()
        }
    }

    private func generateAllDefaultCourses() {
        // Only run pre-generation logic once if the DB is empty or needs populating
        if courses.count < 4 {
            // 1. AI Adaptive Program (matching current onboarding goal/level)
            generateAdaptiveCourse()
            
            // 2. Flexibility Journey (Level 1)
            generatePredefinedCourse(
                title: "program.flexibility.title",
                desc: "program.flexibility.desc",
                level: 1,
                poses: ["cat_cow", "downward_dog", "cobra", "seated_forward_bend", "seated_twist", "triangle", "pigeon"]
            )
            
            // 3. Core Strength Builder (Level 2)
            generatePredefinedCourse(
                title: "program.strength.title",
                desc: "program.strength.desc",
                level: 2,
                poses: ["warrior_i", "warrior_ii", "utkatasana", "plank", "boat", "half_moon", "bakasana"]
            )
            
            // 4. Calm & Restoration (Level 1)
            generatePredefinedCourse(
                title: "program.calm.title",
                desc: "program.calm.desc",
                level: 1,
                poses: ["balasana", "corpse", "cat_cow", "bridge", "seated_forward_bend"]
            )
        }
    }

    private func generateAdaptiveCourse() {
        // Avoid duplicating adaptive course — store stable keys, resolve at display.
        let adaptiveTitleKey = titleKey(for: app.onboardingGoalKey)
        if courses.contains(where: { $0.title == adaptiveTitleKey }) { return }

        let level = experienceLevel(for: app.onboardingLevelKey)
        let pool = posePool(for: app.onboardingGoalKey, level: level)
        let days = 30

        let course = YogaCourse(
            title: adaptiveTitleKey,
            desc: "course.adaptive.desc",
            level: level
        )
        modelContext.insert(course)

        for i in 1...days {
            let poseKey = pool[(i - 1) % pool.count]
            let day = CourseDay(
                dayNumber: i,
                isCompleted: false,
                poseName: poseKey,
                durationMinutes: 8 + (i / 4)
            )
            modelContext.insert(day)
            course.days.append(day)
        }

        try? modelContext.save()
    }

    private func generatePredefinedCourse(title: String, desc: String, level: Int, poses: [String]) {
        if courses.contains(where: { $0.title == title }) { return }
        
        let course = YogaCourse(
            title: title,
            desc: desc,
            level: level
        )
        modelContext.insert(course)
        
        let days = 14
        for i in 1...days {
            let poseKey = poses[(i - 1) % poses.count]
            let day = CourseDay(
                dayNumber: i,
                isCompleted: false,
                poseName: poseKey,
                durationMinutes: 10 + (i / 3)
            )
            modelContext.insert(day)
            course.days.append(day)
        }
        try? modelContext.save()
    }

    // MARK: - Helper Methods

    private func localizedTitle(for course: YogaCourse) -> String {
        let resolved = L(course.title)
        if resolved != course.title { return resolved }
        return Self.fallbackCopy[course.title]?.title ?? course.title
    }

    private func localizedDesc(for course: YogaCourse) -> String {
        if course.desc == "course.adaptive.desc" {
            let format = L(course.desc, course.days.count)
            if format != course.desc { return format }
            return "A \(course.days.count)-day path tailored to your goal and level."
        }
        let resolved = L(course.desc)
        if resolved != course.desc { return resolved }
        return Self.fallbackCopy[course.title]?.desc ?? course.desc
    }

    /// Honest English fallbacks when String Catalog keys are missing (avoids raw `program.*.title` UI).
    /// Also keyed by legacy English titles for pre-migration SwiftData rows.
    private static let fallbackCopy: [String: (title: String, desc: String)] = [
        "program.flexibility.title": (
            "Flexibility Journey",
            "Gentle mobility and lengthening over 14 days."
        ),
        "program.strength.title": (
            "Core Strength Builder",
            "Standing and core-focused strength over 14 days."
        ),
        "program.calm.title": (
            "Calm & Restoration",
            "Restorative poses to settle the nervous system."
        ),
        "course.adaptive.title.flexibility": (
            "Adaptive Flexibility",
            "Personalized daily sessions for mobility."
        ),
        "course.adaptive.title.strength": (
            "Adaptive Strength",
            "Personalized daily sessions for strength."
        ),
        "course.adaptive.title.calm": (
            "Adaptive Calm",
            "Personalized daily sessions for restoration."
        ),
        "Flexibility Journey": (
            "Flexibility Journey",
            "Gentle mobility and lengthening over 14 days."
        ),
        "Core Strength Builder": (
            "Core Strength Builder",
            "Standing and core-focused strength over 14 days."
        ),
        "Calm & Restoration": (
            "Calm & Restoration",
            "Restorative poses to settle the nervous system."
        ),
    ]

    private func experienceLevel(for key: String) -> Int {
        switch key {
        case "onb.level.advanced": return 3
        case "onb.level.intermediate": return 2
        default: return 1
        }
    }

    private func titleKey(for goalKey: String) -> String {
        switch goalKey {
        case "onb.goal.strength": return "course.adaptive.title.strength"
        case "onb.goal.calm": return "course.adaptive.title.calm"
        default: return "course.adaptive.title.flexibility"
        }
    }

    private func posePool(for goalKey: String, level: Int) -> [String] {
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

    private func paletteFor(_ course: YogaCourse) -> [Color] {
        let key = course.title.lowercased()
        if key.contains("flexibility") {
            return [.orange, .pink]
        } else if key.contains("strength") {
            return [.red, .purple]
        } else if key.contains("calm") {
            return [.indigo, .cyan]
        } else {
            return [.mint, .teal]
        }
    }

    private func iconFor(_ course: YogaCourse) -> String {
        let key = course.title.lowercased()
        // Use SF Symbols that exist on iOS 17+ (`figure.stretch` does not).
        if key.contains("flexibility") {
            return "figure.cooldown"
        } else if key.contains("strength") {
            return "bolt.heart.fill"
        } else if key.contains("calm") {
            return "heart.fill"
        } else {
            return "sparkles"
        }
    }

    private func difficultyLabel(_ level: Int) -> String {
        switch level {
        case 3: return "ADVANCED"
        case 2: return "INTERMEDIATE"
        default: return "BEGINNER"
        }
    }

    private func difficultyColor(_ level: Int) -> Color {
        switch level {
        case 3: return .red
        case 2: return .orange
        default: return .mint
        }
    }
}
