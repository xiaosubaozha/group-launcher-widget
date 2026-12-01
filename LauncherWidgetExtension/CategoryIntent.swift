import AppIntents
import WidgetKit

/// Switches the category shown by the widget, without opening the host app.
/// The selected category is kept in the App Group shared defaults when the
/// group was granted at install time, otherwise in this extension's own
/// UserDefaults (see AppGroup.swift).
struct CategoryIntent: AppIntent {
    static var title: LocalizedStringResource = "切换分类"
    static var openAppWhenRun: Bool = false

    @Parameter(title: "分类")
    var category: String

    init() {}

    init(category: String) {
        self.category = category
    }

    func perform() async throws -> some IntentResult {
        AppGroup.categoryDefaults.set(category, forKey: "selectedCategory")
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
