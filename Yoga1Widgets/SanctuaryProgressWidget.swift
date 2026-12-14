import Foundation
import SwiftUI
import WidgetKit

private enum WidgetDeepLinkURL {
    static let sanctuary = URL(string: "yoga1://sanctuary")
    static let startToday = URL(string: "yoga1://start-today")
}

private struct SanctuaryWidgetPalette {
    let isDark: Bool

    static let parchment = Color(red: 0.961, green: 0.949, blue: 0.922) // #F5F2EB
    static let obsidian = Color(red: 0.043, green: 0.055, blue: 0.051)  // #0B0E0D
    static let sage = Color(red: 0.659, green: 0.722, blue: 0.600)      // #A8B899
    static let deepSage = Color(red: 0.310, green: 0.478, blue: 0.396)  // #4F7A65
    static let terracotta = Color(red: 0.769, green: 0.482, blue: 0.357) // #C47B5B

    var background: Color { isDark ? Self.obsidian : Self.parchment }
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
        isDark ? Color(red: 0.635, green: 0.698, blue: 0.675) : Color(red: 0.369, green: 0.400, blue: 0.373)
    }
    var accent: Color { isDark ? Self.sage : Self.deepSage }
    var softSage: Color { Self.sage }
    var warmAccent: Color { Self.terracotta }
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
        let snapshot = WidgetDataStore.load()
        let nextHour = Calendar.current.date(byAdding: .hour, value: 1, to: now)
            ?? now.addingTimeInterval(3600)
        let entry = SanctuaryProgressEntry(date: now, snapshot: snapshot)
        completion(Timeline(entries: [entry], policy: .after(nextHour)))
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
                Image(systemName: stageSymbol(for: snapshot.sanctuaryStageRawValue))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()

                Spacer(minLength: 4)

                streakPill(days: snapshot.streakDays)
            }

            Spacer(minLength: 0)

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.sanctuaryStageTitle)
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)

                    Text(snapshot.practicedToday ? "Practiced today" : "Weekly goal")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(snapshot.practicedToday ? palette.accent : palette.secondaryText)
                        .lineLimit(1)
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
                HStack(spacing: 6) {
                    Image(systemName: stageSymbol(for: snapshot.sanctuaryStageRawValue))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .widgetAccentable()

                    Text(snapshot.sanctuaryStageTitle)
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
                        Spacer(minLength: 4)
                        Text(snapshot.xpToNextStage > 0 ? "\(snapshot.xpToNextStage) left" : "Max")
                            .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.secondaryText)
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    streakPill(days: snapshot.streakDays)

                    Text("\(snapshot.sessionsThisWeek)/\(weeklyTarget) wk")
                        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.secondaryText)
                        .lineLimit(1)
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
                Spacer(minLength: 4)
                Text("Sanctuary")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.accent)
            }

            Text(snapshot.suggestedPracticeTitle)
                .font(.system(size: 15, weight: .semibold, design: .serif))
                .foregroundStyle(palette.primaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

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
                Text(snapshot.sanctuaryStageTitle)
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                    .lineLimit(1)
            }

            ProgressView(value: weeklyProgress)
                .widgetAccentable()

            Text("\(snapshot.sessionsThisWeek)/\(weeklyTarget) weekly goal")
                .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    func weeklyGoalRing(progress: Double, sessions: Int, target: Int) -> some View {
        ZStack {
            Circle()
                .stroke(palette.border, lineWidth: 5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(palette.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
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
