internal import SwiftUI
import Foundation

/// Curated daily practice styles powering variety and themed routines on the Today tab.
enum DailyPracticeArchetype: String, CaseIterable, Identifiable, Hashable, Sendable {
    // Restore (4)
    case easeBack
    case eveningUnwind
    case spineDecompression
    case nervousSystemReset

    // Balanced (4)
    case morningAwakening
    case hipMobilityFlow
    case mindfulBalance
    case fullBodyHarmony

    // Energize (4)
    case vinyasaIgnite
    case coreStrength
    case warriorFlow
    case heartOpenerBoost

    var id: String { rawValue }

    var intensity: PracticeIntensity {
        switch self {
        case .easeBack, .eveningUnwind, .spineDecompression, .nervousSystemReset:
            return .restore
        case .morningAwakening, .hipMobilityFlow, .mindfulBalance, .fullBodyHarmony:
            return .balanced
        case .vinyasaIgnite, .coreStrength, .warriorFlow, .heartOpenerBoost:
            return .energize
        }
    }

    var titleKey: String { "today.arch.\(rawValue).title" }
    var tagKey: String { "today.arch.\(rawValue).tag" }
    var subtitleKey: String { "today.arch.\(rawValue).sub" }

    var title: String { L(titleKey) }
    var styleTag: String { L(tagKey) }
    var subtitle: String { L(subtitleKey) }

    var symbolName: String {
        switch self {
        case .easeBack: return "leaf.fill"
        case .eveningUnwind: return "moon.stars.fill"
        case .spineDecompression: return "figure.flexibility"
        case .nervousSystemReset: return "wind"
        case .morningAwakening: return "sunrise.fill"
        case .hipMobilityFlow: return "figure.yoga"
        case .mindfulBalance: return "scope"
        case .fullBodyHarmony: return "circle.lefthalf.filled"
        case .vinyasaIgnite: return "flame.fill"
        case .coreStrength: return "bolt.fill"
        case .warriorFlow: return "figure.strengthtraining.traditional"
        case .heartOpenerBoost: return "sparkles"
        }
    }

    var preferredBreathKey: String {
        switch self {
        case .easeBack: return "breath.deep"
        case .eveningUnwind: return "breath.relax_478"
        case .spineDecompression: return "breath.coherent"
        case .nervousSystemReset: return "breath.alternate"
        case .morningAwakening: return "breath.coherent"
        case .hipMobilityFlow: return "breath.deep"
        case .mindfulBalance: return "breath.alternate"
        case .fullBodyHarmony: return "breath.box"
        case .vinyasaIgnite: return "breath.fire"
        case .coreStrength: return "breath.box"
        case .warriorFlow: return "breath.fire"
        case .heartOpenerBoost: return "breath.coherent"
        }
    }

    var poseKeys: [String] {
        switch self {
        case .easeBack:
            return ["neck_release", "cat_cow", "thread_the_needle", "sphinx", "supine_twist", "balasana", "corpse"]
        case .eveningUnwind:
            return ["neck_release", "seated_side_stretch", "legs_up_wall", "happy_baby", "supine_twist", "balasana", "corpse"]
        case .spineDecompression:
            return ["neck_release", "cat_cow", "thread_the_needle", "puppy_pose", "sphinx", "cobra", "supine_twist", "balasana"]
        case .nervousSystemReset:
            return ["neck_release", "seated_side_stretch", "standing_forward_fold", "puppy_pose", "happy_baby", "legs_up_wall", "corpse"]
        case .morningAwakening:
            return ["tadasana", "cat_cow", "seated_side_stretch", "downward_dog", "low_lunge", "warrior_i", "standing_forward_fold", "balasana"]
        case .hipMobilityFlow:
            return ["cat_cow", "downward_dog", "low_lunge", "malasana", "lizard_lunge", "pigeon", "seated_forward_bend", "happy_baby"]
        case .mindfulBalance:
            return ["tadasana", "downward_dog", "vrksasana", "warrior_ii", "triangle", "half_moon", "seated_twist", "corpse"]
        case .fullBodyHarmony:
            return ["seated_side_stretch", "cobra", "downward_dog", "bridge", "warrior_i", "seated_twist", "standing_forward_fold", "balasana"]
        case .vinyasaIgnite:
            return ["downward_dog", "cobra", "warrior_i", "warrior_ii", "plank", "utkatasana", "triangle", "standing_forward_fold"]
        case .coreStrength:
            return ["cat_cow", "downward_dog", "plank", "bridge", "boat", "utkatasana", "bakasana", "balasana"]
        case .warriorFlow:
            return ["tadasana", "downward_dog", "low_lunge", "warrior_i", "warrior_ii", "triangle", "half_moon", "supine_twist"]
        case .heartOpenerBoost:
            return ["neck_release", "sphinx", "cobra", "puppy_pose", "low_lunge", "bridge", "camel", "balasana"]
        }
    }

    var gradient: [Color] {
        switch self {
        case .easeBack: return [Color(hex: 0x4F7A65), Color(hex: 0x89B09A)]
        case .eveningUnwind: return [Color(hex: 0x3A4E7A), Color(hex: 0x7A90B8)]
        case .spineDecompression: return [Color(hex: 0x2E7D6B), Color(hex: 0x76B8A3)]
        case .nervousSystemReset: return [Color(hex: 0x5B6E9C), Color(hex: 0x69B4A6)]
        case .morningAwakening: return [Color(hex: 0xD98245), Color(hex: 0xE5B869)]
        case .hipMobilityFlow: return [Color(hex: 0x3D8B89), Color(hex: 0x68B39F)]
        case .mindfulBalance: return [Color(hex: 0x4C6B8A), Color(hex: 0x3DD6B5)]
        case .fullBodyHarmony: return [Color(hex: 0x4F7A65), Color(hex: 0xC96F4B)]
        case .vinyasaIgnite: return [Color(hex: 0xC96F4B), Color(hex: 0xE5B869)]
        case .coreStrength: return [Color(hex: 0xB84A39), Color(hex: 0x4F7A65)]
        case .warriorFlow: return [Color(hex: 0x6B5CA5), Color(hex: 0xC96F4B)]
        case .heartOpenerBoost: return [Color(hex: 0xD07A57), Color(hex: 0x8E7CC3)]
        }
    }

    static func archetypes(for intensity: PracticeIntensity, includeEaseBack: Bool = false) -> [DailyPracticeArchetype] {
        allCases.filter { arch in
            guard arch.intensity == intensity else { return false }
            return includeEaseBack || arch != .easeBack
        }
    }
}
