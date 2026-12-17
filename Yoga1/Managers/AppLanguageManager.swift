import Foundation
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case english = "en"
    case russian = "ru"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .system: "lang.system"
        case .english: "lang.english"
        case .russian: "lang.russian"
        }
    }
}

/// Manages optional in-app language override (`System / English / Русский`) across SwiftUI, `L(_:_:)`, and Widgets.
@MainActor
@Observable
final class AppLanguageManager {
    static let shared = AppLanguageManager()
    nonisolated static let defaultsKey = "yoga_selected_language_v1"

    var selectedLanguage: AppLanguage {
        didSet {
            guard selectedLanguage != oldValue else { return }
            Self.persistSelection(selectedLanguage.rawValue)
        }
    }

    init(defaults: UserDefaults = .standard) {
        let raw = defaults.string(forKey: Self.defaultsKey) ?? AppLanguage.system.rawValue
        self.selectedLanguage = AppLanguage(rawValue: raw) ?? .system
    }

    nonisolated deinit {}

    var currentLocale: Locale {
        switch selectedLanguage {
        case .system: .autoupdatingCurrent
        case .english: Locale(identifier: "en")
        case .russian: Locale(identifier: "ru")
        }
    }

    func resetToSystem() {
        selectedLanguage = .system
        UserDefaults.standard.removeObject(forKey: Self.defaultsKey)
        WidgetDataStore.sharedDefaults().removeObject(forKey: Self.defaultsKey)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    nonisolated static var overrideLanguageCode: String? {
        let raw = UserDefaults.standard.string(forKey: defaultsKey)
            ?? WidgetDataStore.sharedDefaults().string(forKey: defaultsKey)
        switch raw {
        case AppLanguage.english.rawValue: return "en"
        case AppLanguage.russian.rawValue: return "ru"
        default: return nil
        }
    }

    nonisolated static var activeBundle: Bundle {
        guard let code = overrideLanguageCode,
              let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }

    nonisolated static var formattingLocale: Locale {
        if let code = overrideLanguageCode {
            return Locale(identifier: code)
        }
        return .current
    }

    private static func persistSelection(_ rawValue: String) {
        if rawValue == AppLanguage.system.rawValue {
            UserDefaults.standard.removeObject(forKey: defaultsKey)
            WidgetDataStore.sharedDefaults().removeObject(forKey: defaultsKey)
        } else {
            UserDefaults.standard.set(rawValue, forKey: defaultsKey)
            WidgetDataStore.sharedDefaults().set(rawValue, forKey: defaultsKey)
        }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
