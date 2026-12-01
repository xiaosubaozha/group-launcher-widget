import Foundation

/// One tappable app icon inside a group.
/// `scheme` is the URL opened on tap: a custom URL scheme (e.g. "weixin://")
/// opens the app directly; an https URL opens Safari. Schemes below are
/// examples — a real build would let the user pick their own apps.
struct LauncherApp: Identifiable {
    let id = UUID()
    let name: String
    let scheme: String
    let symbol: String // SF Symbol name
}

struct LauncherGroup {
    let title: String
    let apps: [LauncherApp]
}

struct LauncherCategory: Identifiable {
    let id: String
    let title: String
    let groups: [LauncherGroup]
}

enum LauncherData {
    static let categories: [LauncherCategory] = [
        LauncherCategory(id: "daily", title: "日常", groups: [
            LauncherGroup(title: "社交", apps: [
                LauncherApp(name: "微信", scheme: "weixin://", symbol: "message.fill"),
                LauncherApp(name: "QQ", scheme: "mqq://", symbol: "bubble.left.and.bubble.right.fill"),
                LauncherApp(name: "微博", scheme: "sinaweibo://", symbol: "at"),
                LauncherApp(name: "抖音", scheme: "snssdk1128://", symbol: "music.note"),
            ]),
            LauncherGroup(title: "购物", apps: [
                LauncherApp(name: "淘宝", scheme: "taobao://", symbol: "bag.fill"),
                LauncherApp(name: "京东", scheme: "openapp.jdmobile://", symbol: "cart.fill"),
                LauncherApp(name: "拼多多", scheme: "pinduoduo://", symbol: "gift.fill"),
                LauncherApp(name: "美团", scheme: "imeituan://", symbol: "cup.and.saucer.fill"),
            ]),
            LauncherGroup(title: "出行", apps: [
                LauncherApp(name: "高德", scheme: "iosamap://", symbol: "map.fill"),
                LauncherApp(name: "百度地图", scheme: "baidumap://", symbol: "location.fill"),
                LauncherApp(name: "滴滴", scheme: "didi://", symbol: "car.fill"),
                LauncherApp(name: "携程", scheme: "ctrip://", symbol: "airplane"),
            ]),
        ]),
        LauncherCategory(id: "work", title: "工作", groups: [
            LauncherGroup(title: "办公", apps: [
                LauncherApp(name: "钉钉", scheme: "dingtalk://", symbol: "briefcase.fill"),
                LauncherApp(name: "飞书", scheme: "lark://", symbol: "person.2.fill"),
                LauncherApp(name: "企微", scheme: "wxwork://", symbol: "building.2.fill"),
                LauncherApp(name: "邮箱", scheme: "mailto:", symbol: "envelope.fill"),
            ]),
            LauncherGroup(title: "效率", apps: [
                LauncherApp(name: "备忘录", scheme: "mobilenotes://", symbol: "note.text"),
                LauncherApp(name: "日历", scheme: "calshow://", symbol: "calendar"),
                LauncherApp(name: "提醒", scheme: "x-apple-reminder://", symbol: "bell.fill"),
                LauncherApp(name: "快捷指令", scheme: "shortcuts://", symbol: "bolt.fill"),
            ]),
            LauncherGroup(title: "常用", apps: [
                LauncherApp(name: "浏览器", scheme: "https://www.apple.com", symbol: "globe"),
                LauncherApp(name: "百度", scheme: "https://www.baidu.com", symbol: "magnifyingglass"),
                LauncherApp(name: "地图", scheme: "maps://", symbol: "map.fill"),
                LauncherApp(name: "天气", scheme: "https://weather.com", symbol: "sun.max.fill"),
            ]),
        ]),
        LauncherCategory(id: "play", title: "娱乐", groups: [
            LauncherGroup(title: "视频", apps: [
                LauncherApp(name: "抖音", scheme: "snssdk1128://", symbol: "music.note"),
                LauncherApp(name: "B站", scheme: "bilibili://", symbol: "play.rectangle.fill"),
                LauncherApp(name: "爱奇艺", scheme: "iqiyi://", symbol: "tv.fill"),
                LauncherApp(name: "优酷", scheme: "youku://", symbol: "play.fill"),
            ]),
            LauncherGroup(title: "音乐", apps: [
                LauncherApp(name: "QQ音乐", scheme: "qqmusic://", symbol: "headphones"),
                LauncherApp(name: "网易云", scheme: "orpheus://", symbol: "music.quarternote.3"),
                LauncherApp(name: "酷狗", scheme: "kugoumusic://", symbol: "waveform"),
                LauncherApp(name: "Apple Music", scheme: "music://", symbol: "music.note.list"),
            ]),
            LauncherGroup(title: "阅读", apps: [
                LauncherApp(name: "微信读书", scheme: "weread://", symbol: "book.fill"),
                LauncherApp(name: "知乎", scheme: "zhihu://", symbol: "lightbulb.fill"),
                LauncherApp(name: "小红书", scheme: "xhsdiscover://", symbol: "camera.fill"),
                LauncherApp(name: "浏览器", scheme: "https://www.apple.com", symbol: "globe"),
            ]),
        ]),
        LauncherCategory(id: "travel", title: "出行", groups: [
            LauncherGroup(title: "导航", apps: [
                LauncherApp(name: "高德", scheme: "iosamap://", symbol: "map.fill"),
                LauncherApp(name: "百度地图", scheme: "baidumap://", symbol: "location.fill"),
                LauncherApp(name: "Apple 地图", scheme: "maps://", symbol: "map"),
                LauncherApp(name: "天气", scheme: "https://weather.com", symbol: "sun.max.fill"),
            ]),
            LauncherGroup(title: "打车订票", apps: [
                LauncherApp(name: "滴滴", scheme: "didi://", symbol: "car.fill"),
                LauncherApp(name: "携程", scheme: "ctrip://", symbol: "airplane"),
                LauncherApp(name: "飞猪", scheme: "fliggy://", symbol: "bed.double.fill"),
                LauncherApp(name: "航旅纵横", scheme: "umetrip://", symbol: "paperplane.fill"),
            ]),
            LauncherGroup(title: "随手", apps: [
                LauncherApp(name: "相机", scheme: "camera://", symbol: "camera.fill"),
                LauncherApp(name: "备忘录", scheme: "mobilenotes://", symbol: "note.text"),
                LauncherApp(name: "微信", scheme: "weixin://", symbol: "message.fill"),
                LauncherApp(name: "浏览器", scheme: "https://www.apple.com", symbol: "globe"),
            ]),
        ]),
    ]

    /// Categories with the user's saved groups applied, if any were saved in
    /// the main app. Saved groups only replace the groups of a category with
    /// the same id; anything missing falls back to the hardcoded groups, so
    /// the widget never shows a blank screen.
    static func resolvedCategories() -> [LauncherCategory] {
        guard let defaults = AppGroup.sharedDefaults,
              let saved = SharedStore.loadSavedCategories(from: defaults) else {
            return categories
        }
        return categories.map { hardcoded in
            guard let stored = saved.first(where: { $0.id == hardcoded.id }) else {
                return hardcoded
            }
            let groups = stored.groups.map { storedGroup in
                LauncherGroup(
                    title: storedGroup.title,
                    apps: storedGroup.apps.map { storedApp in
                        LauncherApp(name: storedApp.name, scheme: storedApp.scheme, symbol: storedApp.symbol)
                    }
                )
            }
            guard !groups.isEmpty else { return hardcoded }
            return LauncherCategory(id: hardcoded.id, title: hardcoded.title, groups: groups)
        }
    }
}
