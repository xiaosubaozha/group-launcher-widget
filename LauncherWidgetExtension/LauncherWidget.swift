import WidgetKit
import SwiftUI

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> LauncherEntry {
        LauncherEntry(date: Date(), category: LauncherData.categories[0])
    }

    func getSnapshot(in context: Context, completion: @escaping (LauncherEntry) -> Void) {
        completion(LauncherEntry(date: Date(), category: currentCategory()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LauncherEntry>) -> Void) {
        let entry = LauncherEntry(date: Date(), category: currentCategory())
        completion(Timeline(entries: [entry], policy: .never))
    }

    private func currentCategory() -> LauncherCategory {
        let id = AppGroup.categoryDefaults.string(forKey: "selectedCategory")
            ?? LauncherData.categories[0].id
        return LauncherData.categories.first(where: { $0.id == id })
            ?? LauncherData.categories[0]
    }
}

struct LauncherEntry: TimelineEntry {
    let date: Date
    let category: LauncherCategory
}

struct LauncherWidgetEntryView: View {
    var entry: LauncherEntry

    var body: some View {
        HStack(spacing: 10) {
            VStack(spacing: 10) {
                ForEach(entry.category.groups, id: \.title) { group in
                    GroupCard(group: group)
                }
            }
            CategoryPill(selectedID: entry.category.id)
        }
        .padding(10)
    }
}

struct GroupCard: View {
    let group: LauncherGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(group.title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack(spacing: 0) {
                ForEach(group.apps) { app in
                    Link(destination: URL(string: app.scheme)!) {
                        VStack(spacing: 3) {
                            Image(systemName: app.symbol)
                                .font(.system(size: 20))
                                .frame(width: 40, height: 40)
                                .background(.white.opacity(0.25), in: Circle())
                            Text(app.name)
                                .font(.system(size: 9))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct CategoryPill: View {
    let selectedID: String

    var body: some View {
        VStack(spacing: 8) {
            ForEach(LauncherData.categories) { cat in
                Button(intent: CategoryIntent(category: cat.id)) {
                    Text(cat.title)
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 44)
                        .padding(.vertical, 10)
                        .background(
                            cat.id == selectedID
                                ? Color.accentColor
                                : Color.white.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct LauncherWidget: Widget {
    let kind: String = "LauncherWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LauncherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("分组启动器")
        .description("毛玻璃分组 + 右边分类切换条，点图标直接打开对应 App。")
        .supportedFamilies([.systemLarge])
        .containerBackground(Color.clear, for: .widget)
    }
}
