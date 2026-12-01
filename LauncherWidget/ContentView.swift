import SwiftUI

/// The containing app is only a thin shell: the real feature lives in the
/// home-screen widget. This screen just explains how to add it.
struct ContentView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("怎么用") {
                    Text("长按桌面 → 点左上角 + → 搜“分组启动器”→ 选大尺寸小组件，放到桌面上。")
                    Text("点右边竖条切换分类（日常 / 工作 / 娱乐 / 出行），点图标直接打开对应 App。")
                }
                Section("说明") {
                    Text("这是一个测试原型：分组默认写死在小组件里；主 App 和小组件之间用 App Groups 共享数据（装机时由 SideStore 授予），如果授不下来就用写死的分组。点图标用 URL Scheme 打开对应 App。")
                }
            }
            .navigationTitle("分组启动器")
        }
    }
}
