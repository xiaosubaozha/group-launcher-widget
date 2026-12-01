import Foundation

/// Resolves the App Group shared by the host app and the widget extension.
///
/// SideStore / AltStore register the group with Apple at install time and
/// rewrite its identifier to `group.<name>.<TEAMID>`, recording the granted
/// name in `ALTAppGroups` in the Info.plist of the app and of every appex.
/// So at runtime we read `ALTAppGroups` first and only fall back to the
/// literal group id declared in the entitlements files.
///
/// `UserDefaults(suiteName:)` returns nil when the group was not granted, so
/// callers must fall back to `.standard` — the widget then uses its built-in
/// groups and never shows a blank screen.
enum AppGroup {
    /// Literal group id declared in the entitlements files.
    static let literalGroupID = "group.com.xiaosubaozha.launcherwidget"

    /// The group id actually granted at install time, or the literal id.
    static var resolvedGroupID: String {
        if let granted = Bundle.main.infoDictionary?["ALTAppGroups"] as? [String],
           let first = granted.first, !first.isEmpty {
            return first
        }
        return literalGroupID
    }

    /// Shared defaults for the app + widget, or nil when the group was not granted.
    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: resolvedGroupID)
    }

    /// Defaults to use for the selected-category state: shared when available,
    /// otherwise this process's own standard defaults.
    static var categoryDefaults: UserDefaults {
        sharedDefaults ?? .standard
    }
}

// MARK: - Saved groups (shared between the app and the widget)

/// One app the user picked in the main app, as stored in the shared defaults.
/// Stored as plain data (name / scheme / SF Symbol) so the widget only has
/// to decode and render — it never needs the app catalog.
struct StoredApp: Codable, Equatable, Identifiable {
    let name: String
    let scheme: String
    let symbol: String

    var id: String { name + "|" + scheme }

    static func == (lhs: StoredApp, rhs: StoredApp) -> Bool {
        lhs.name == rhs.name && lhs.scheme == rhs.scheme && lhs.symbol == rhs.symbol
    }
}

struct StoredGroup: Codable, Equatable {
    let title: String
    var apps: [StoredApp]
}

struct StoredCategory: Codable, Equatable {
    let id: String
    var groups: [StoredGroup]
}

/// Reads / writes the user's saved groups in the shared App Group defaults.
/// The widget prefers these over its hardcoded groups; when nothing was
/// saved (or the group was not granted) the widget falls back to hardcoded.
enum SharedStore {
    static let savedCategoriesKey = "savedCategories.v1"

    static func loadSavedCategories(from defaults: UserDefaults) -> [StoredCategory]? {
        guard let data = defaults.data(forKey: savedCategoriesKey) else { return nil }
        return try? JSONDecoder().decode([StoredCategory].self, from: data)
    }

    static func saveCategories(_ categories: [StoredCategory], to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(categories) else { return }
        defaults.set(data, forKey: savedCategoriesKey)
    }

    static func clearSavedCategories(in defaults: UserDefaults) {
        defaults.removeObject(forKey: savedCategoriesKey)
    }
}
