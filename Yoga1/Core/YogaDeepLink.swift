import Foundation

nonisolated enum YogaDeepLink: Equatable, Sendable {
    case startToday
    case sanctuary
    case builder
    case breathing

    private var host: String {
        switch self {
        case .startToday: return "start-today"
        case .sanctuary: return "sanctuary"
        case .builder: return "builder"
        case .breathing: return "breathing"
        }
    }

    var url: URL {
        var components = URLComponents()
        components.scheme = "yoga1"
        components.host = host
        return components.url ?? URL(fileURLWithPath: "/")
    }

    static func parse(_ url: URL) -> YogaDeepLink? {
        guard url.scheme?.lowercased() == "yoga1" else { return nil }
        let host = url.host?.lowercased() ?? ""
        let target = host.isEmpty
            ? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
            : host
        switch target {
        case "start-today": return .startToday
        case "sanctuary": return .sanctuary
        case "builder": return .builder
        case "breathing": return .breathing
        default: return nil
        }
    }
}
