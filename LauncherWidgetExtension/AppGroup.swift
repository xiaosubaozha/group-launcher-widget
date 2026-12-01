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
