import Foundation
internal import SwiftUI

enum SanctuaryStage: Int, CaseIterable, Identifiable, Sendable {
    case seedling = 1
    case stoneCourtyard = 2
    case bambooGrove = 3
    case lotusPond = 4
    case mistPavilion = 5
    case eternalSanctuary = 6

    var id: Int { rawValue }

    var minimumXP: Int {
        switch self {
        case .seedling: return 0
        case .stoneCourtyard: return 100
        case .bambooGrove: return 350
        case .lotusPond: return 700
        case .mistPavilion: return 1200
        case .eternalSanctuary: return 2000
        }
    }

    var nextStage: SanctuaryStage? {
        SanctuaryStage(rawValue: rawValue + 1)
    }

    var assetName: String {
        "sanctuary_stage_\(rawValue)"
    }

    var titleKey: String { "sanctuary.stage.\(rawValue).title" }
    var subtitleKey: String { "sanctuary.stage.\(rawValue).subtitle" }
    var title: String { L(titleKey) }
    var subtitle: String { L(subtitleKey) }

    var symbolName: String {
        switch self {
        case .seedling: return "leaf.fill"
        case .stoneCourtyard: return "square.grid.3x3.fill"
        case .bambooGrove: return "tree.fill"
        case .lotusPond: return "drop.fill"
        case .mistPavilion: return "building.columns.fill"
        case .eternalSanctuary: return "sparkles"
        }
    }

    var fallbackColors: [Color] {
        switch self {
        case .seedling: return [Color(hex: 0x4F7A65), Color(hex: 0x89B09A)]
        case .stoneCourtyard: return [Color(hex: 0x6B7F78), Color(hex: 0xB89F7D)]
        case .bambooGrove: return [Color(hex: 0x2F6F5E), Color(hex: 0x70B79B)]
        case .lotusPond: return [Color(hex: 0x3D8B89), Color(hex: 0xC96F4B)]
        case .mistPavilion: return [Color(hex: 0x2E5C6E), Color(hex: 0xE5B869)]
        case .eternalSanctuary: return [Color(hex: 0x3DD6B5), Color(hex: 0xE5B869)]
        }
    }

    static func stage(forXP xp: Int) -> SanctuaryStage {
        allCases.last { xp >= $0.minimumXP } ?? .seedling
    }

    func progress(forXP xp: Int) -> Double {
        guard let next = nextStage else { return 1.0 }
        let span = max(1, next.minimumXP - minimumXP)
        let current = max(0, xp - minimumXP)
        return min(1.0, Double(current) / Double(span))
    }
}
