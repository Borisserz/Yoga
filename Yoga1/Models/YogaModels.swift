internal import SwiftUI
import Foundation

// MARK: - Pose Category

/// A coarse grouping used to filter poses on the Practice screen. `rawValue` is
/// a stable, language-independent key; the user-facing label is localized.
enum PoseCategory: String, CaseIterable, Identifiable, Hashable {
    case strength
    case flexibility
    case balance
    case restorative

    var id: String { rawValue }

    var title: String {
        switch self {
        case .strength:    return L("category.strength")
        case .flexibility: return L("category.flexibility")
        case .balance:     return L("category.balance")
        case .restorative: return L("category.restorative")
        }
    }

    /// SF Symbol shown on the filter chip.
    var icon: String {
        switch self {
        case .strength:    return "bolt.fill"
        case .flexibility: return "figure.cooldown"
        case .balance:     return "scalemass.fill"
        case .restorative: return "moon.stars.fill"
        }
    }

    /// Accent color for the filter chip.
    var tint: Color {
        switch self {
        case .strength:    return .orange
        case .flexibility: return .mint
        case .balance:     return .purple
        case .restorative: return .indigo
        }
    }
}

// MARK: - Body Focus Zone & Flow Arc

/// Target body or wellness zones used to tag poses and assemble custom flows.
enum BodyFocusZone: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case back
    case neck
    case hips
    case shoulders
    case core
    case hamstrings
    case calm

    var id: String { rawValue }
}

/// Structural phase of a pose within a guided yoga flow arc.
enum FlowArcPhase: String, CaseIterable, Codable, Hashable, Sendable {
    case warmup
    case main
    case peak
    case cooldown
}

// MARK: - Yoga Pose

/// A yoga pose. `key` is a stable, language-independent identifier used both by
/// the AI analyzer factory (`YogaPoseAnalyzer.getAlgorithm(for:)`) and to look
/// up localized content. User-facing text is resolved from the String Catalog.
struct YogaPose: Identifiable, Hashable {
    let id = UUID()
    let key: String
    let sanskrit: String          // Latin transliteration — same in every language
    let level: Int
    let holdSeconds: Int
    let gradient: [Color]
    let stepCount: Int
    let category: PoseCategory
    let focusZones: Set<BodyFocusZone>
    let arcPhase: FlowArcPhase

    init(
        key: String,
        sanskrit: String,
        level: Int,
        holdSeconds: Int,
        gradient: [Color],
        category: PoseCategory = .flexibility,
        stepCount: Int = 5,
        focusZones: Set<BodyFocusZone> = [],
        arcPhase: FlowArcPhase = .main
    ) {
        self.key = key
        self.sanskrit = sanskrit
        self.level = level
        self.holdSeconds = holdSeconds
        self.gradient = gradient
        self.category = category
        self.stepCount = stepCount
        self.focusZones = focusZones
        self.arcPhase = arcPhase
    }

    var name: String { L("pose.\(key).name") }
    var focus: String { L("pose.\(key).focus") }
    var mantra: String { L("pose.\(key).mantra") }
    var instructions: [String] { (1...stepCount).map { L("pose.\(key).step\($0)") } }
}

// MARK: - Breathing Pattern

struct BreathPattern: Identifiable, Hashable {
    let id = UUID()
    let titleKey: String
    let inhale: Double
    let hold: Double
    let exhale: Double
    let rounds: Int
    let color: Color

    init(titleKey: String, inhale: Double, hold: Double, exhale: Double, rounds: Int, color: Color) {
        self.titleKey = titleKey
        self.inhale = inhale
        self.hold = hold
        self.exhale = exhale
        self.rounds = rounds
        self.color = color
    }

    var title: String { L(titleKey) }

    /// Formats integer durations without decimals (`4`) and fractional durations cleanly (`5.5`).
    static func formattedSeconds(_ seconds: Double, locale: Locale = AppLanguageManager.formattingLocale) -> String {
        let rounded = (seconds * 10).rounded() / 10
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded))"
        }
        return String(format: "%.1f", locale: locale, rounded)
    }
}

// MARK: - Challenge Quest

struct ChallengeQuest: Identifiable, Hashable {
    let id = UUID()
    let keyPrefix: String
    let duration: Int
    let icon: String
    let palette: [Color]

    init(keyPrefix: String, duration: Int, icon: String, palette: [Color]) {
        self.keyPrefix = keyPrefix
        self.duration = duration
        self.icon = icon
        self.palette = palette
    }

    var title: String { L("\(keyPrefix).title") }
    var subtitle: String { L("\(keyPrefix).subtitle") }
    var reward: String { L("\(keyPrefix).reward") }
    var description: String { L("\(keyPrefix).description") }
}

// MARK: - Session Record (persisted history)

struct SessionRecord: Identifiable, Codable, Hashable {
    var id: UUID
    var date: Date
    var durationMinutes: Int
    var poseKey: String?
    var poseKeys: [String]?
    /// AI accuracy for the session, 0...1, when the camera coach was used.
    var accuracy: Double?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        durationMinutes: Int,
        poseKey: String? = nil,
        poseKeys: [String]? = nil,
        accuracy: Double? = nil
    ) {
        self.id = id
        self.date = date
        self.durationMinutes = durationMinutes
        self.poseKey = poseKey
        self.poseKeys = poseKeys
        self.accuracy = accuracy
    }
}

// MARK: - Journal Entry (persisted)

struct JournalEntry: Identifiable, Codable, Hashable {
    var id: UUID
    var date: Date
    var text: String

    init(id: UUID = UUID(), date: Date = Date(), text: String) {
        self.id = id
        self.date = date
        self.text = text
    }
}
