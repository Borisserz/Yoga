import Foundation
import SwiftUI
import WidgetKit

private enum WidgetDeepLinkURL {
    static let sanctuary = URL(string: "yoga1://sanctuary")
    static let startToday = URL(string: "yoga1://start-today")
}

private struct SanctuaryWidgetPalette {
    let isDark: Bool

    static let warmSand = Color(red: 0.965, green: 0.945, blue: 0.914)      // #F6F1E9
    static let obsidianJade = Color(red: 0.047, green: 0.067, blue: 0.063)  // #0C1110
    static let nightJade = Color(red: 0.239, green: 0.839, blue: 0.710)     // #3DD6B5
    static let deepSage = Color(red: 0.310, green: 0.478, blue: 0.396)      // #4F7A65
    static let warmGold = Color(red: 0.898, green: 0.722, blue: 0.412)      // #E5B869
    static let terracotta = Color(red: 0.788, green: 0.435, blue: 0.294)    // #C96F4B

    var background: Color { isDark ? Self.obsidianJade : Self.warmSand }
    var cardSurface: Color {
        isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)
    }
    var border: Color {
        isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
    }
    var primaryText: Color {
        isDark ? Color(red: 0.957, green: 0.969, blue: 0.961) : Color(red: 0.118, green: 0.141, blue: 0.129)
    }
    var secondaryText: Color {
        isDark ? Color(red: 0.624, green: 0.690, blue: 0.667) : Color(red: 0.369, green: 0.400, blue: 0.373)
    }
    var accent: Color { isDark ? Self.nightJade : Self.deepSage }
    var softSage: Color { Self.nightJade }
    var warmAccent: Color { isDark ? Self.warmGold : Self.terracotta }
}

struct SanctuaryProgressEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSanctuarySnapshot
}

struct SanctuaryProgressProvider: TimelineProvider {
    func placeholder(in context: Context) -> SanctuaryProgressEntry {
        SanctuaryProgressEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SanctuaryProgressEntry) -> Void) {
        let snapshot = context.isPreview ? .placeholder : WidgetDataStore.load()
        completion(SanctuaryProgressEntry(date: .now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SanctuaryProgressEntry>) -> Void) {
        let now = Date()
        let cal = Calendar.current
        let snapshot = WidgetDataStore.load(now: now)
        let nextHour = cal.date(byAdding: .hour, value: 1, to: now)
            ?? now.addingTimeInterval(3600)
        let tomorrowStart = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: now) ?? nextHour)
        let refreshDate = min(nextHour, tomorrowStart)
        let entry = SanctuaryProgressEntry(date: now, snapshot: snapshot)
        var entries = [entry]
        if tomorrowStart <= nextHour {
            entries.append(SanctuaryProgressEntry(date: tomorrowStart, snapshot: snapshot.normalized(at: tomorrowStart, calendar: cal)))
        }
        completion(Timeline(entries: entries, policy: .after(refreshDate)))
    }
}

struct SanctuaryProgressWidget: Widget {
    let kind = "SanctuaryProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SanctuaryProgressProvider()) { entry in
            SanctuaryProgressWidgetView(entry: entry)
        }
        .configurationDisplayName("Sanctuary Progress")
        .description("Track your daily streak, weekly yoga goal, and Sanctuary growth.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct SanctuaryProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    let entry: SanctuaryProgressEntry

    private var palette: SanctuaryWidgetPalette {
        SanctuaryWidgetPalette(isDark: colorScheme == .dark)
    }

    private var widgetLocale: Locale {
        switch WidgetDataStore.sharedDefaults().string(forKey: "yoga_selected_language_v1") {
        case "en": return Locale(identifier: "en")
        case "ru": return Locale(identifier: "ru")
        default: return .autoupdatingCurrent
        }
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .accessoryCircular:
                accessoryCircularView
            case .accessoryRectangular:
                accessoryRectangularView
            default:
                smallView
            }
        }
        .environment(\.locale, widgetLocale)
        .widgetURL(WidgetDeepLinkURL.sanctuary)
        .containerBackground(for: .widget) {
            widgetBackground
        }
    }

    @ViewBuilder
    private var widgetBackground: some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular:
            Color.clear
        default:
            ZStack {
                palette.background
                RadialGradient(
                    colors: [
                        palette.softSage.opacity(palette.isDark ? 0.16 : 0.22),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 170
                )
                RadialGradient(
                    colors: [
                        palette.warmAccent.opacity(palette.isDark ? 0.10 : 0.12),
                        Color.clear
                    ],
                    center: .bottomLeading,
                    startRadius: 6,
                    endRadius: 150
                )
            }
        }
    }

    private var smallView: some View {
        let snapshot = entry.snapshot
        let weeklyTarget = max(1, snapshot.weeklyTargetDays)
        let weeklyProgress = min(1.0, max(0.0, Double(snapshot.sessionsThisWeek) / Double(weeklyTarget)))

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 6) {
                stageCrest(rawValue: snapshot.sanctuaryStageRawValue, size: 28)

                Spacer(minLength: 4)

                streakPill(days: snapshot.streakDays)
            }

            Spacer(minLength: 0)

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizedStageTitle(for: snapshot.sanctuaryStageRawValue))
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)

                    Text(snapshot.practicedToday ? "Practiced today" : "Weekly goal")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(snapshot.practicedToday ? palette.accent : palette.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                Spacer(minLength: 0)

                weeklyGoalRing(
                    progress: weeklyProgress,
                    sessions: snapshot.sessionsThisWeek,
                    target: weeklyTarget
                )
            }
        }
    }

    private var mediumView: some View {
        let snapshot = entry.snapshot
        let weeklyTarget = max(1, snapshot.weeklyTargetDays)
        let xpProgress = stageXPProgress(for: snapshot)

        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    stageCrest(rawValue: snapshot.sanctuaryStageRawValue, size: 30)

                    Text(localizedStageTitle(for: snapshot.sanctuaryStageRawValue))
                        .font(.system(size: 16, weight: .semibold, design: .serif))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: xpProgress)
                        .tint(palette.accent)
                        .widgetAccentable()

                    HStack {
                        Text("\(snapshot.totalXP) XP")
                            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        Text(snapshot.xpToNextStage > 0 ? "\(snapshot.xpToNextStage) left" : "Max")
                            .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    streakPill(days: snapshot.streakDays)

                    Text("\(snapshot.sessionsThisWeek)/\(weeklyTarget) wk")
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            mediumSuggestedCard(snapshot: snapshot)
        }
    }
}

private extension SanctuaryProgressWidgetView {
    func mediumSuggestedCard(snapshot: WidgetSanctuarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("TODAY")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                Text("Sanctuary")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            suggestedPracticeTitleText(snapshot.suggestedPracticeTitle)
                .font(.system(size: 15, weight: .semibold, design: .serif))
                .foregroundStyle(palette.primaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.82)

            Text("\(max(1, snapshot.suggestedMinutes)) min")
                .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.secondaryText)

            Spacer(minLength: 0)

            if let startURL = WidgetDeepLinkURL.startToday {
                Link(destination: startURL) {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text(snapshot.practicedToday ? "Practice Again" : "Start Today")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .foregroundStyle(palette.isDark ? Color.black : Color.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 10)
                    .background(palette.accent, in: Capsule())
                }
                .widgetAccentable()
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.cardSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    var accessoryCircularView: some View {
        let snapshot = entry.snapshot
        let weeklyTarget = max(1, snapshot.weeklyTargetDays)
        let weeklyProgress = min(1.0, max(0.0, Double(snapshot.sessionsThisWeek) / Double(weeklyTarget)))

        return Gauge(value: weeklyProgress) {
            Image(systemName: "figure.yoga")
        } currentValueLabel: {
            Text("\(snapshot.streakDays)d")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
    }

    var accessoryRectangularView: some View {
        let snapshot = entry.snapshot
        let weeklyTarget = max(1, snapshot.weeklyTargetDays)
        let weeklyProgress = min(1.0, max(0.0, Double(snapshot.sessionsThisWeek) / Double(weeklyTarget)))

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 11, weight: .bold))
                    .widgetAccentable()
                Text("\(snapshot.streakDays)d")
                    .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                Text(verbatim: "•")
                    .foregroundStyle(.secondary)
                Text(localizedStageTitle(for: snapshot.sanctuaryStageRawValue))
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            ProgressView(value: weeklyProgress)
                .widgetAccentable()

            Text("\(snapshot.sessionsThisWeek)/\(weeklyTarget) weekly goal")
                .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func localizedStageTitle(for rawValue: Int) -> LocalizedStringKey {
        switch rawValue {
        case 2: return "Stone Courtyard"
        case 3: return "Bamboo Grove"
        case 4: return "Lotus Pond"
        case 5: return "Mist Pavilion"
        case 6: return "Eternal Sanctuary"
        default: return "Seedling"
        }
    }

    func suggestedPracticeTitleText(_ title: String) -> Text {
        if title == "Morning Flow" || title == "Daily Yoga" {
            return Text(LocalizedStringKey(title))
        }
        return Text(title)
    }

    func streakPill(days: Int) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.warmAccent)
                .widgetAccentable()
            Text("\(days)d")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.primaryText)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(palette.warmAccent.opacity(palette.isDark ? 0.18 : 0.14), in: Capsule())
    }

    func stageCrest(rawValue: Int, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [palette.accent.opacity(palette.isDark ? 0.28 : 0.20), palette.warmAccent.opacity(0.06)],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.6
                    )
                )
            Circle()
                .strokeBorder(palette.accent.opacity(0.35), lineWidth: 1)
            Image(systemName: stageSymbol(for: rawValue))
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(palette.accent)
                .widgetAccentable()
        }
        .frame(width: size, height: size)
    }

    func weeklyGoalRing(progress: Double, sessions: Int, target: Int) -> some View {
        ZStack {
            Circle()
                .stroke(palette.border, lineWidth: 5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    LinearGradient(
                        colors: [palette.accent, palette.warmAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            Text(verbatim: "\(sessions)/\(target)")
                .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.primaryText)
        }
        .frame(width: 44, height: 44)
    }

    func stageSymbol(for rawValue: Int) -> String {
        switch rawValue {
        case 1: return "leaf.fill"
        case 2: return "square.grid.3x3.fill"
        case 3: return "tree.fill"
        case 4: return "drop.fill"
        case 5: return "building.columns.fill"
        case 6: return "sparkles"
        default: return "leaf.fill"
        }
    }

    func stageXPProgress(for snapshot: WidgetSanctuarySnapshot) -> Double {
        guard snapshot.xpToNextStage > 0 else { return 1.0 }
        let currentMin: Int
        switch snapshot.sanctuaryStageRawValue {
        case 1: currentMin = 0
        case 2: currentMin = 100
        case 3: currentMin = 350
        case 4: currentMin = 700
        case 5: currentMin = 1200
        default: currentMin = 2000
        }
        let nextMin = snapshot.totalXP + snapshot.xpToNextStage
        let span = max(1, nextMin - currentMin)
        return min(1.0, max(0.0, Double(snapshot.totalXP - currentMin) / Double(span)))
    }
}
