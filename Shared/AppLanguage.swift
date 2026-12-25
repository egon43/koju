import Foundation

/// In-app language choice. `.system` follows the phone's language.
///
/// SwiftUI `Text` follows the `\.locale` environment set in `RootView`.
/// Strings built in code go through `localized(_:)` so they follow the same choice.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, et, en, ru

    static let storageKey = "appLanguage"

    static var current: AppLanguage {
        AppLanguage(rawValue: SharedDefaults.store.string(forKey: storageKey) ?? "") ?? .system
    }

    var id: String { rawValue }

    var locale: Locale {
        self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue)
    }

    /// Each language is named in itself, so anyone can find theirs.
    var nativeName: String {
        switch self {
        case .system: localized("Telefoni keel")
        case .et: "Eesti"
        case .en: "English"
        case .ru: "Русский"
        }
    }

    fileprivate var bundle: Bundle? {
        guard self != .system,
              let path = Bundle.main.path(forResource: rawValue, ofType: "lproj") else { return nil }
        return Bundle(path: path)
    }
}

/// `String(localized:)` that respects the in-app language choice.
func localized(_ key: String.LocalizationValue) -> String {
    let language = AppLanguage.current
    guard let bundle = language.bundle else { return String(localized: key) }
    return String(localized: key, bundle: bundle, locale: language.locale)
}
