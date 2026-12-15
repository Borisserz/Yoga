internal import SwiftUI

struct StreakDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var flameScaleInner: CGFloat = 0.96
    @State private var flameScaleMiddle: CGFloat = 0.96
    @State private var flameScaleOuter: CGFloat = 0.96
    @State private var flameOffsetMiddle: CGFloat = 0
    @State private var flameOffsetOuter: CGFloat = 0
    @State private var flameRotationMiddle: Double = 0
    @State private var flameRotationOuter: Double = 0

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

    private func dayLetter(for date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = .current
        fmt.dateFormat = "E"
        return String(fmt.string(from: date).prefix(1))
    }

    private func dayNumber(for date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = .current
        fmt.dateFormat = "d"
        return fmt.string(from: date)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: true)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    closeHeader(palette: palette)
                    heroFlameSection(palette: palette)
                    calendarGridSection(palette: palette)
                    milestonesSection(palette: palette)
                }
                .padding()
            }
        }
        .onAppear(perform: startFlameAnimationsIfAllowed)
    }

    private func closeHeader(palette: SanctuaryPalette) -> some View {
        HStack {
            Spacer()
            Button {
                HapticsManager.shared.playLightImpact()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(10)
                    .sanctuaryGlass(cornerRadius: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
        .padding(.bottom, 4)
    }

    private func heroFlameSection(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.12))
                    .frame(width: 140, height: 140)
                    .blur(radius: 8)
                    .scaleEffect(flameScaleOuter * 1.05)

                Image(systemName: "flame.fill")
                    .font(.system(size: 78))
                    .foregroundStyle(LinearGradient(colors: [.red, .orange.opacity(0.6)], startPoint: .bottom, endPoint: .top))
                    .opacity(0.55)
                    .scaleEffect(flameScaleOuter)
                    .offset(y: flameOffsetOuter)
                    .rotationEffect(.degrees(flameRotationOuter))
                    .blur(radius: 1.0)

                Image(systemName: "flame.fill")
                    .font(.system(size: 66))
                    .foregroundStyle(LinearGradient(colors: [.orange, .yellow.opacity(0.8)], startPoint: .bottom, endPoint: .top))
                    .opacity(0.85)
                    .scaleEffect(flameScaleMiddle)
                    .offset(y: flameOffsetMiddle)
                    .rotationEffect(.degrees(flameRotationMiddle))

                Image(systemName: "flame.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(LinearGradient(colors: [.yellow, .white], startPoint: .bottom, endPoint: .top))
                    .scaleEffect(flameScaleInner)
                    .shadow(color: .orange.opacity(0.45), radius: 6)
            }
            .frame(width: 150, height: 150)

            Text(L("%lld Day Streak", app.streakDays))
                .font(SanctuaryFont.serifDisplay(28))
                .foregroundStyle(palette.textPrimary)

            Text("You're building a beautiful habit!")
                .font(SanctuaryFont.roundedBody(14))
                .foregroundStyle(palette.textSecondary)
        }
    }

    private func calendarGridSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Last 14 Days")
                        .font(SanctuaryFont.roundedTitle(16))
                        .foregroundStyle(palette.textPrimary)
                    Text("Flame signals active practice days")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Image(systemName: "calendar.badge.clock")
                    .font(.title3)
                    .foregroundStyle(palette.secondaryAccent)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 7), spacing: 16) {
                ForEach(last14Days, id: \.self) { date in
                    dayCell(for: date, palette: palette)
                }
            }
        }
        .padding(20)
        .sanctuaryGlass(cornerRadius: 28)
    }

    private func dayCell(for date: Date, palette: SanctuaryPalette) -> some View {
        let completed = didPractice(on: date)
        let isToday = Calendar.current.isDateInToday(date)

        return VStack(spacing: 8) {
            Text(dayLetter(for: date))
                .font(SanctuaryFont.roundedCaption(10))
                .foregroundStyle(palette.textSecondary)

            ZStack {
                if completed {
                    Circle()
                        .fill(LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom))
                        .frame(width: 38, height: 38)
                        .shadow(color: .orange.opacity(0.45), radius: 6, y: 2)
                        .overlay(Circle().strokeBorder(isToday ? palette.textPrimary : Color.clear, lineWidth: 1.5))

                    Image(systemName: "flame.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                } else {
                    Circle()
                        .fill(palette.elevatedSurface)
                        .frame(width: 38, height: 38)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isToday
                                        ? AnyShapeStyle(palette.secondaryAccent)
                                        : AnyShapeStyle(palette.border),
                                    lineWidth: isToday ? 1.5 : 1
                                )
                        )

                    Text(dayNumber(for: date))
                        .font(SanctuaryFont.roundedCaption(12))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    private func milestonesSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Milestones")
                .font(SanctuaryFont.roundedTitle(16))
                .foregroundStyle(palette.textPrimary)

            MilestoneCard(
                title: "First Step",
                description: "Start your first yoga session",
                unlocked: app.earnedAchievements.contains("achievement.first_step"),
                icon: "checkmark.circle.fill",
                color: palette.primaryAccent,
                palette: palette
            )
            .card3DTilt()

            MilestoneCard(
                title: "7-Day Streak",
                description: "Practice 7 days in a row",
                unlocked: app.streakDays >= 7 || app.earnedAchievements.contains("achievement.streak_7"),
                icon: "flame.fill",
                color: .orange,
                palette: palette
            )
            .card3DTilt()

            MilestoneCard(
                title: "30-Day Streak",
                description: "Practice 30 days in a row",
                unlocked: app.streakDays >= 30 || app.earnedAchievements.contains("achievement.streak_30"),
                icon: "crown.fill",
                color: .purple,
                palette: palette
            )
            .card3DTilt()
        }
        .padding(20)
        .sanctuaryGlass(cornerRadius: 28)
    }

    private func startFlameAnimationsIfAllowed() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
            flameScaleInner = 1.08
            flameOffsetMiddle = -4
        }
        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
            flameScaleMiddle = 1.05
            flameRotationMiddle = 5
        }
        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
            flameScaleOuter = 1.03
            flameRotationOuter = -5
            flameOffsetOuter = -2
        }
    }
}

private struct MilestoneCard: View {
    let title: LocalizedStringKey
    let description: LocalizedStringKey
    let unlocked: Bool
    let icon: String
    let color: Color
    let palette: SanctuaryPalette

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(unlocked ? color.opacity(0.16) : palette.elevatedSurface)
                    .frame(width: 46, height: 46)

                if unlocked {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(color)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(palette.textSecondary.opacity(0.55))
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(unlocked ? palette.textPrimary : palette.textSecondary)

                Text(description)
                    .font(SanctuaryFont.roundedBody(11))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            if unlocked {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(LinearGradient(colors: [.orange, .yellow], startPoint: .top, endPoint: .bottom))
            } else {
                Text("Locked")
                    .font(SanctuaryFont.roundedCaption(10))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.elevatedSurface, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .sanctuaryGlass(cornerRadius: 20, tint: unlocked ? color.opacity(0.08) : nil)
    }
}
