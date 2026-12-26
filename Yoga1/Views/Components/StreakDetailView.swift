internal import SwiftUI

struct StreakDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    private var last14Days: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<14).reversed().compactMap { offset in
            cal.date(byAdding: .day, value: -offset, to: today)
        }
    }

    private func didPractice(on date: Date) -> Bool {
        let cal = Calendar.current
        return app.sessions.contains { cal.isDate($0.date, inSameDayAs: date) }
    }

    private static let dayHeaderFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = AppLanguageManager.formattingLocale
        fmt.dateFormat = "ccc"
        return fmt
    }()

    private static let accessibleDateFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = AppLanguageManager.formattingLocale
        fmt.dateStyle = .medium
        fmt.timeStyle = .none
        return fmt
    }()

    private static let dayNumberFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = AppLanguageManager.formattingLocale
        fmt.dateFormat = "d"
        return fmt
    }()

    private func dayHeader(for date: Date) -> String {
        Self.dayHeaderFormatter.locale = AppLanguageManager.formattingLocale
        return Self.dayHeaderFormatter.string(from: date).localizedCapitalized
    }

    private func dayNumber(for date: Date) -> String {
        Self.dayNumberFormatter.locale = AppLanguageManager.formattingLocale
        return Self.dayNumberFormatter.string(from: date)
    }

    private func accessibleDayLabel(for date: Date) -> String {
        Self.accessibleDateFormatter.locale = AppLanguageManager.formattingLocale
        return Self.accessibleDateFormatter.string(from: date)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    heroFlameSection(palette: palette)
                    calendarGridSection(palette: palette)
                    milestonesSection(palette: palette)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Streak")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    }
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.primaryAccent)
                }
            }
        }
    }

    private func heroFlameSection(palette: SanctuaryPalette) -> some View {
        let hasStreak = app.streakDays > 0

        return VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(hasStreak ? palette.streakFlame.opacity(palette.isDark ? 0.16 : 0.12) : palette.subtleFill)
                    .frame(width: 96, height: 96)

                Image(systemName: hasStreak ? "flame.fill" : "flame")
                    .font(.system(size: 44, weight: hasStreak ? .semibold : .regular))
                    .foregroundStyle(hasStreak ? palette.streakFlame : palette.streakEmber)
            }
            .accessibilityHidden(true)

            Text(L("%lld Day Streak", app.streakDays))
                .font(SanctuaryFont.serifDisplay(28))
                .foregroundStyle(palette.textPrimary)

            Text(hasStreak ? LocalizedStringKey("You're building a beautiful habit!") : LocalizedStringKey("Start your streak with one calm session today"))
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func calendarGridSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Last 14 Days")
                    .font(SanctuaryFont.roundedTitle(16))
                    .foregroundStyle(palette.textPrimary)
                Text("Flame signals active practice days")
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 12) {
                ForEach(Array(last14Days.prefix(7)), id: \.self) { date in
                    Text(dayHeader(for: date))
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                ForEach(last14Days, id: \.self) { date in
                    dayCell(for: date, palette: palette)
                }
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func dayCell(for date: Date, palette: SanctuaryPalette) -> some View {
        let completed = didPractice(on: date)
        let isToday = Calendar.current.isDateInToday(date)

        return ZStack {
            if completed {
                Circle()
                    .fill(palette.streakFlame)
                    .frame(width: 36, height: 36)
                    .overlay(Circle().strokeBorder(isToday ? palette.textPrimary : Color.clear, lineWidth: 1.5))

                Image(systemName: "flame.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.isDark ? .black : .white)
            } else {
                Circle()
                    .fill(palette.subtleFill)
                    .frame(width: 36, height: 36)
                    .overlay(
                        Circle()
                            .strokeBorder(isToday ? palette.primaryAccent : Color.clear, lineWidth: 1.5)
                    )

                Text(dayNumber(for: date))
                    .font(SanctuaryFont.roundedCaption(12).monospacedDigit())
                    .foregroundStyle(isToday ? palette.textPrimary : palette.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibleDayLabel(for: date))
        .accessibilityValue(completed ? (isToday ? L("Practiced today") : L("Practiced")) : L("Rest day"))
    }

    private func milestonesSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Milestones")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.textPrimary)

            VStack(spacing: 0) {
                MilestoneRow(
                    title: "First Step",
                    description: "Start your first yoga session",
                    unlocked: app.earnedAchievements.contains("achievement.first_step"),
                    icon: "checkmark.circle.fill",
                    color: palette.primaryAccent,
                    palette: palette
                )

                Divider().overlay(palette.border).padding(.leading, 40)

                MilestoneRow(
                    title: "7-Day Streak",
                    description: "Practice 7 days in a row",
                    unlocked: app.streakDays >= 7 || app.earnedAchievements.contains("achievement.streak_7"),
                    icon: "flame.fill",
                    color: palette.streakFlame,
                    palette: palette
                )

                Divider().overlay(palette.border).padding(.leading, 40)

                MilestoneRow(
                    title: "30-Day Streak",
                    description: "Practice 30 days in a row",
                    unlocked: app.streakDays >= 30 || app.earnedAchievements.contains("achievement.streak_30"),
                    icon: "crown.fill",
                    color: palette.calmIndigo,
                    palette: palette
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
        }
    }
}

private struct MilestoneRow: View {
    let title: LocalizedStringKey
    let description: LocalizedStringKey
    let unlocked: Bool
    let icon: String
    let color: Color
    let palette: SanctuaryPalette

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: unlocked ? icon : "lock.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(unlocked ? color : palette.textTertiary)
                .frame(width: 26, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(unlocked ? palette.textPrimary : palette.textSecondary)

                Text(description)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            if unlocked {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
            } else {
                Text("Locked")
                    .font(SanctuaryFont.roundedCaption(12))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(.vertical, 12)
    }
}
