# 分组启动器小组件（测试原型）

MoYo 风格的 iPhone 分组启动器小组件：毛玻璃分组（3 组 × 4 个 App 图标）
+ 右边竖向分类切换条，点图标直接打开对应 App。

## 这是什么

一个一次性的验证原型，用来回答一个问题：**能不能不花钱，给 iPhone 做
一个类似 MoYo 图标启动的小组件 App，走 SideStore 免费装上？**

- SwiftUI App（编辑器：自己选 App、分组）+ WidgetKit 小组件扩展
- 部署目标 iOS 17.0（可交互小组件需要 iOS 17+）
- 分组和 App 列表默认写死在小组件里（`LauncherWidgetExtension/LauncherData.swift`）；主 App 里可以自己选 App、分组，保存后写进 App Groups 共享数据，小组件优先读保存过的分组，没保存过时用默认写死的分组
- 主 App 和小组件之间用 App Groups 共享数据：两边各有一份 entitlements
  文件声明 `group.com.xiaosubaozha.launcherwidget`；打包前用 entitlements
  做 ad-hoc 临时签名，让 SideStore 在安装时读到权限申请并授予（改写后
  的组名记在 `ALTAppGroups` 里，运行时先读它）；授不下来时小组件自动
  回退到写死分组，不白屏。详见 `APP-GROUPS-FINDINGS.md`。
- 分类切换用 AppIntent + 共享 UserDefaults 实现
- 点图标用 `Link` + URL Scheme 打开对应 App

## 怎么编（免费）

公开仓库 + GitHub Actions 标准 macOS runner 是免费的。
`.github/workflows/build.yml` 用 `CODE_SIGNING_ALLOWED=NO` 编一个未签名
的包，打成 `.ipa`，供 SideStore 在手机上用免费 Apple ID 重签名安装。

## 还没验证过的

- SideStore 在真机上装这个未签名 .ipa 是否成功（没碰过用户手机）
- 小组件在 iOS 27 真机上的实际表现（分类切换、点图标开 App、毛玻璃）
- 免费账号下小组件扩展是否计入 3 个 App 上限、7 天续签是否连小组件一起续

## 状态

测试原型，不保证可用。走不通就删仓库。
