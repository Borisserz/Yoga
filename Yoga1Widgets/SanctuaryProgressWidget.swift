import Foundation
import SwiftUI
import WidgetKit

private enum WidgetDeepLinkURL {
    static let sanctuary = URL(string: "yoga1://sanctuary")
    static let startToday = URL(string: "yoga1://start-today")
    static let breathing = URL(string: "yoga1://breathing")
}

private struct SanctuaryWidgetPalette {
    let isDark: Bool

    static let lightCanvas = Color(red: 1.0, green: 1.0, blue: 1.0)
    static let darkCanvas = Color(red: 0.110, green: 0.110, blue: 0.118)      // #1C1C1E
    static let nightEucalyptus = Color(red: 0.204, green: 0.776, blue: 0.596) // #34C698
    static let deepPine = Color(red: 0.106, green: 0.420, blue: 0.337)        // #1B6B56
    static let breathTealDark = Color(red: 0.251, green: 0.796, blue: 0.878)  // #40CBE0
    static let breathTealLight = Color(red: 0.114, green: 0.561, blue: 0.639) // #1D8FA3
    static let streakOrangeDark = Color(red: 1.0, green: 0.624, blue: 0.039)  // #FF9F0A
    static let streakOrangeLight = Color(red: 0.851, green: 0.467, blue: 0.024)

    var background: Color { isDark ? Self.darkCanvas : Self.lightCanvas }
    var cardSurface: Color {
        isDark ? Color.white.opacity(0.08) : Color(red: 0.949, green: 0.949, blue: 0.969)
    }
    var border: Color {
        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08)
    }
    var primaryText: Color {
        isDark ? .white : Color(red: 0.067, green: 0.075, blue: 0.082)
    }
    var secondaryText: Color {
        isDark ? Color.white.opacity(0.65) : Color.black.opacity(0.58)
    }
    var accent: Color { isDark ? Self.nightEucalyptus : Self.deepPine }
    var onAccent: Color { isDark ? .black : .white }
    var breathTeal: Color { isDark ? Self.breathTealDark : Self.breathTealLight }
    var warmAccent: Color { isDark ? Self.streakOrangeDark : Self.streakOrangeLight }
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
        .configurationDisplayName("Living Sanctuary")
        .description("Watch your 3D Sanctuary tree grow on your Home Screen and jump into a 2-minute breath or today's flow.")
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
            palette.background
        }
    }

    /// Small Home Screen Widget: Living 3D Sanctuary Island centerpiece + streak & XP.
    private var smallView: some View {
        let snapshot = entry.snapshot
        let weeklyTarget = max(1, snapshot.weeklyTargetDays)

        return VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Text(localizedStageTitle(for: snapshot.sanctuaryStageRawValue))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 4)

                streakPill(days: snapshot.streakDays)
            }

            Spacer(minLength: 0)

            stageDiorama(rawValue: snapshot.sanctuaryStageRawValue, size: 78, cornerRadius: 14)

            Spacer(minLength: 0)

            HStack {
                Text("\(snapshot.totalXP) XP")
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.primaryText)
                Spacer(minLength: 4)
                Text("\(snapshot.sessionsThisWeek)/\(weeklyTarget) wk")
                    .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.secondaryText)
            }
        }
    }

    /// Medium Home Screen Widget: Large 112pt 3D Growing Island + evolution progress + 1-tap Today & Breath actions.
    private var mediumView: some View {
        let snapshot = entry.snapshot
        let xpProgress = stageXPProgress(for: snapshot)

        return HStack(spacing: 14) {
            stageDiorama(rawValue: snapshot.sanctuaryStageRawValue, size: 116, cornerRadius: 16)

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(localizedStageTitle(for: snapshot.sanctuaryStageRawValue))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    streakPill(days: snapshot.streakDays)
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
                        Text(snapshot.xpToNextStage > 0 ? LocalizedStringKey("\(snapshot.xpToNextStage) left") : LocalizedStringKey("Max"))
                            .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.secondaryText)
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    if let startURL = WidgetDeepLinkURL.startToday {
                        Link(destination: startURL) {
                            HStack(spacing: 4) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text(snapshot.practicedToday ? LocalizedStringKey("Flow") : LocalizedStringKey("Start"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(palette.onAccent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(palette.accent, in: Capsule())
                        }
                        .widgetAccentable()
                    }

                    if let breathURL = WidgetDeepLinkURL.breathing {
                        Link(destination: breathURL) {
                            HStack(spacing: 4) {
                                Image(systemName: "wind")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Breath")
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(palette.breathTeal)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(palette.cardSurface, in: Capsule())
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private extension SanctuaryProgressWidgetView {
    func stageAssetName(for rawValue: Int) -> String {
        let clamped = min(max(rawValue, 1), 6)
        return "sanctuary_stage_\(clamped)"
    }

    func stageDiorama(rawValue: Int, size: CGFloat, cornerRadius: CGFloat) -> some View {
        Image(decorative: stageAssetName(for: rawValue))
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 0.75)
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
                    .font(.system(size: 12, weight: .semibold))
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

    func streakPill(days: Int) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.warmAccent)
                .widgetAccentable()
            Text("\(days)d")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(palette.primaryText)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(palette.warmAccent.opacity(palette.isDark ? 0.18 : 0.14), in: Capsule())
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
