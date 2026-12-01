import SwiftUI
import WidgetKit

/// The main app is the editor: pick apps from a built-in catalog, put them
/// into the 3 groups of one of the 4 categories, and save. The widget reads
/// the saved groups from the shared App Group defaults (see SharedStore in
/// AppGroup.swift) and falls back to its hardcoded groups when nothing was
/// saved or the group was not granted.
struct ContentView: View {
    static let categoryOrder = ["daily", "work", "play", "travel"]
    static let categoryTitles = ["daily": "日常", "work": "工作", "play": "娱乐", "travel": "出行"]
    static let maxAppsPerGroup = 4

    /// Default group contents, mirroring the widget's hardcoded groups
    /// (LauncherData.categories): group title + app names per category.
    static let defaultGroups: [String: [(title: String, apps: [String])]] = [
        "daily": [
            ("社交", ["微信", "QQ", "微博", "抖音"]),
            ("购物", ["淘宝", "京东", "拼多多", "美团"]),
            ("出行", ["高德", "百度地图", "滴滴", "携程"]),
        ],
        "work": [
            ("办公", ["钉钉", "飞书", "企业微信", "邮箱"]),
            ("效率", ["备忘录", "日历", "提醒事项", "快捷指令"]),
            ("常用", ["浏览器", "百度", "Apple 地图", "天气"]),
        ],
        "play": [
            ("视频", ["抖音", "哔哩哔哩", "爱奇艺", "优酷"]),
            ("音乐", ["QQ音乐", "网易云音乐", "酷狗", "Apple Music"]),
            ("阅读", ["微信读书", "知乎", "小红书", "浏览器"]),
        ],
        "travel": [
            ("导航", ["高德", "百度地图", "Apple 地图", "天气"]),
            ("打车订票", ["滴滴", "携程", "飞猪", "航旅纵横"]),
            ("随手", ["相机", "备忘录", "微信", "浏览器"]),
        ],
    ]

    static func defaultStoredGroups(for categoryID: String) -> [StoredGroup] {
        (defaultGroups[categoryID] ?? []).map { entry in
            StoredGroup(title: entry.title, apps: entry.apps.compactMap { CatalogApp.named($0)?.asStored })
        }
    }

    @State private var selectedCategoryID = "daily"
    @State private var groups: [StoredGroup] = []
    @State private var savedByCategory: [String: [StoredGroup]] = [:]
    @State private var savedMessage: String?
    @State private var showResetConfirm = false
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("分类", selection: $selectedCategoryID) {
                        ForEach(Self.categoryOrder, id: \.self) { id in
                            Text(Self.categoryTitles[id] ?? id).tag(id)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedCategoryID) { oldID, newID in
                        savedByCategory[oldID] = groups
                        groups = savedByCategory[newID] ?? Self.defaultStoredGroups(for: newID)
                    }
                } header: {
                    Text("正在编辑哪个分类")
                }

                ForEach(groups.indices, id: \.self) { index in
                    Section {
                        ForEach(groups[index].apps) { app in
                            HStack {
                                Image(systemName: app.symbol)
                                    .frame(width: 28, height: 28)
                                    .background(.white.opacity(0.2), in: Circle())
                                Text(app.name)
                                Spacer()
                                Button {
                                    groups[index].apps.removeAll { $0 == app }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        NavigationLink {
                            AppPickerView(selected: $groups[index].apps)
                        } label: {
                            Label("添加 App…", systemImage: "plus.circle.fill")
                        }
                    } header: {
                        Text("\(groups[index].title)（\(groups[index].apps.count)/\(Self.maxAppsPerGroup)）")
                    }
                }

                Section {
                    Button("保存到小组件") { save() }
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.borderedProminent)
                    Button("恢复默认分组", role: .destructive) { showResetConfirm = true }
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.bordered)
                    if let savedMessage {
                        Text(savedMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                } footer: {
                    Text(groupStatusText)
                }

                Section("怎么用") {
                    Text("长按桌面 → 点左上角 + → 搜“分组启动器”→ 选大尺寸小组件，放到桌面上。")
                    Text("点右边竖条切换分类（日常 / 工作 / 娱乐 / 出行），点图标直接打开对应 App。")
                    Text("在这里选分类、往分组里加 App，点“保存到小组件”后桌面立刻更新。")
                }
            }
            .navigationTitle("分组启动器")
            .onAppear { loadFromDefaults() }
            .alert("恢复默认分组？", isPresented: $showResetConfirm) {
                Button("恢复默认", role: .destructive) { resetToDefaults() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("会清除你自己选的分组，回到默认分组。")
            }
        }
    }

    private var groupStatusText: String {
        if AppGroup.sharedDefaults == nil {
            return "小组件没拿到共享权限：现在改的只存在这个 App 里，不会同步到小组件。重装一次一般能解决。"
        }
        return "小组件已连通：保存后桌面小组件立刻更新。一组最多 4 个 App。"
    }

    private func loadFromDefaults() {
        guard !loaded else { return }
        loaded = true
        let defaults = AppGroup.categoryDefaults
        let saved = SharedStore.loadSavedCategories(from: defaults)
        for id in Self.categoryOrder {
            if let stored = saved?.first(where: { $0.id == id }) {
                savedByCategory[id] = stored.groups
            } else {
                savedByCategory[id] = Self.defaultStoredGroups(for: id)
            }
        }
        groups = savedByCategory[selectedCategoryID] ?? []
    }

    private func save() {
        var all = savedByCategory
        all[selectedCategoryID] = groups
        let categories = Self.categoryOrder.map { id in
            StoredCategory(id: id, groups: all[id] ?? Self.defaultStoredGroups(for: id))
        }
        // Write the shared data first, then ask the widget to reload.
        SharedStore.saveCategories(categories, to: AppGroup.categoryDefaults)
        savedByCategory = all
        WidgetCenter.shared.reloadAllTimelines()
        savedMessage = "已保存，小组件已刷新"
    }

    private func resetToDefaults() {
        SharedStore.clearSavedCategories(in: AppGroup.categoryDefaults)
        savedByCategory = [:]
        for id in Self.categoryOrder {
            savedByCategory[id] = Self.defaultStoredGroups(for: id)
        }
        groups = savedByCategory[selectedCategoryID] ?? []
        WidgetCenter.shared.reloadAllTimelines()
        savedMessage = "已恢复默认分组"
    }
}

/// One app the user can pick, from a built-in catalog.
/// The scheme is what the widget opens on tap.
struct CatalogApp: Identifiable {
    let name: String
    let scheme: String
    let symbol: String

    var id: String { name + "|" + scheme }

    var asStored: StoredApp { StoredApp(name: name, scheme: scheme, symbol: symbol) }

    static func named(_ name: String) -> CatalogApp? {
        all.first { $0.name == name }
    }

    static let all: [CatalogApp] = [
        CatalogApp(name: "微信", scheme: "weixin://", symbol: "message.fill"),
        CatalogApp(name: "QQ", scheme: "mqq://", symbol: "bubble.left.and.bubble.right.fill"),
        CatalogApp(name: "微博", scheme: "sinaweibo://", symbol: "at"),
        CatalogApp(name: "抖音", scheme: "snssdk1128://", symbol: "music.note"),
        CatalogApp(name: "淘宝", scheme: "taobao://", symbol: "bag.fill"),
        CatalogApp(name: "京东", scheme: "openapp.jdmobile://", symbol: "cart.fill"),
        CatalogApp(name: "拼多多", scheme: "pinduoduo://", symbol: "gift.fill"),
        CatalogApp(name: "美团", scheme: "imeituan://", symbol: "cup.and.saucer.fill"),
        CatalogApp(name: "支付宝", scheme: "alipay://", symbol: "creditcard.fill"),
        CatalogApp(name: "高德", scheme: "iosamap://", symbol: "map.fill"),
        CatalogApp(name: "百度地图", scheme: "baidumap://", symbol: "location.fill"),
        CatalogApp(name: "滴滴", scheme: "didi://", symbol: "car.fill"),
        CatalogApp(name: "携程", scheme: "ctrip://", symbol: "airplane"),
        CatalogApp(name: "哔哩哔哩", scheme: "bilibili://", symbol: "play.rectangle.fill"),
        CatalogApp(name: "知乎", scheme: "zhihu://", symbol: "lightbulb.fill"),
        CatalogApp(name: "小红书", scheme: "xhsdiscover://", symbol: "camera.fill"),
        CatalogApp(name: "网易云音乐", scheme: "orpheus://", symbol: "music.quarternote.3"),
        CatalogApp(name: "QQ音乐", scheme: "qqmusic://", symbol: "headphones"),
        CatalogApp(name: "酷狗", scheme: "kugoumusic://", symbol: "waveform"),
        CatalogApp(name: "Apple Music", scheme: "music://", symbol: "music.note.list"),
        CatalogApp(name: "爱奇艺", scheme: "iqiyi://", symbol: "tv.fill"),
        CatalogApp(name: "优酷", scheme: "youku://", symbol: "play.fill"),
        CatalogApp(name: "微信读书", scheme: "weread://", symbol: "book.fill"),
        CatalogApp(name: "百度", scheme: "https://www.baidu.com", symbol: "magnifyingglass"),
        CatalogApp(name: "Safari", scheme: "https://www.apple.com", symbol: "safari.fill"),
        CatalogApp(name: "浏览器", scheme: "https://www.apple.com", symbol: "globe"),
        CatalogApp(name: "电话", scheme: "tel://", symbol: "phone.fill"),
        CatalogApp(name: "短信", scheme: "sms://", symbol: "text.bubble.fill"),
        CatalogApp(name: "相机", scheme: "camera://", symbol: "camera.fill"),
        CatalogApp(name: "相册", scheme: "photos-redirect://", symbol: "photo.fill"),
        CatalogApp(name: "日历", scheme: "calshow://", symbol: "calendar"),
        CatalogApp(name: "备忘录", scheme: "mobilenotes://", symbol: "note.text"),
        CatalogApp(name: "设置", scheme: "App-Prefs://", symbol: "gearshape.fill"),
        CatalogApp(name: "钉钉", scheme: "dingtalk://", symbol: "briefcase.fill"),
        CatalogApp(name: "飞书", scheme: "lark://", symbol: "person.2.fill"),
        CatalogApp(name: "企业微信", scheme: "wxwork://", symbol: "building.2.fill"),
        CatalogApp(name: "邮箱", scheme: "mailto:", symbol: "envelope.fill"),
        CatalogApp(name: "提醒事项", scheme: "x-apple-reminder://", symbol: "bell.fill"),
        CatalogApp(name: "快捷指令", scheme: "shortcuts://", symbol: "bolt.fill"),
        CatalogApp(name: "飞猪", scheme: "fliggy://", symbol: "bed.double.fill"),
        CatalogApp(name: "航旅纵横", scheme: "umetrip://", symbol: "paperplane.fill"),
        CatalogApp(name: "Apple 地图", scheme: "maps://", symbol: "map"),
        CatalogApp(name: "天气", scheme: "https://weather.com", symbol: "sun.max.fill"),
    ]
}

/// Pick apps for one group. Tapping toggles; a group holds at most 4 apps.
struct AppPickerView: View {
    @Binding var selected: [StoredApp]

    var body: some View {
        List(CatalogApp.all) { app in
            Button {
                toggle(app)
            } label: {
                HStack {
                    Image(systemName: app.symbol)
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.2), in: Circle())
                    Text(app.name)
                    Spacer()
                    if selected.contains(app.asStored) {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.tint)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .navigationTitle("选 App")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggle(_ app: CatalogApp) {
        let stored = app.asStored
        if let index = selected.firstIndex(of: stored) {
            selected.remove(at: index)
        } else if selected.count < ContentView.maxAppsPerGroup {
            selected.append(stored)
        }
    }
}
