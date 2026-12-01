# App Groups 核查结论：拖进去分类的功能能不能做

核查时间：2026-12-02 凌晨。结论先说：**能做，但要改原型，且最终要靠真机实测裁决。**

用户要的功能：在 App 里自己选 App、分到组里，小组件跟着变（“拖进去分类”）。

## 结论

| 问题 | 结论 |
|---|---|
| 免费 Apple ID + SideStore 下，App Groups 能不能用 | **能，但有条件**：必须让安装包“带着” App Groups 的权限申请（见“必须改的三处”），运行时从 `ALTAppGroups` 读实际被授予的组名，不能写死组名 |
| 只写死分组（当前原型） | 不用 App Groups 也能跑，但 App 里改分组小组件不会同步 |
| 最终裁决 | 只能靠真机实测：SideStore 0.7.0 在 iOS 27 上装这个包，看小组件能不能读到共享数据 |

## 为什么之前两份证据打架

两边说的根本不是同一条路：

- **“不能用”那派（PulseLoop、Codemia 等）说的是 Xcode 免费直连真机那条路**：Xcode 的免费 Personal Team 自动配给（free provisioning）拒绝把 App Groups 写进描述文件。PulseLoop 文档原话：“Free Apple IDs cannot provision App Groups. Every free-signing tool below (Sideloadly, AltStore, SideStore, Feather, ESign with a free cert) strips that entitlement at sign time.”
- **“能用”那派说的是侧载工具直接调苹果开发者服务 API 那条路**：AltStore / SideStore 不走 Xcode，它们在安装时直接向苹果注册 App ID 并打开 App Groups 能力，组名改写成 `group.<原名>.<TEAMID>`，再把实际授予的组名写进 App 和每个 appex 的 Info.plist（键名 `ALTAppGroups`），App 和小组件运行时先读这个键。

## “能用”的证据（按分量排序）

1. **AltServer 源码级文档（rileytestut/AltServer-Windows，DeepWiki 整理）**
   - “App group identifiers are suffixed with the team identifier”（AltServerApp.cpp 1112）。
   - 安装前改 Info.plist：`ALTAppGroups` = “Array of group IDs — App groups from provisioning profile entitlements”，主 App 和每个扩展都写。
   - https://deepwiki.com/rileytestut/AltServer-Windows/3.3-code-signing-and-installation-phase
2. **Silveran Reader（真实已上架使用的 App，免费 Apple ID + AltStore，2026-09 修好）**
   - 小组件一开始是空白的，原因是组名写死了；改成运行时解析 AltStore 实际授予的组（`ALTAppGroups` → `SILVERAN_WIDGET_APP_GROUP` → 字面量）后，小组件能正常读数据。
   - 原话：“AltStore resign rewrites the granted id to `group.com.punkrally.reader.<TEAMID>` and records it in `ALTAppGroups` on the app **and each appex**; the app/widget read that key first at runtime.”
   - 关键细节：他们的包一开始也是 `CODE_SIGNING_ALLOWED=NO` 编的未签名包，Mach-O 里**没有 entitlements**，AltStore 读不到申请就从不建组；改成在打包前用 entitlements 文件临时签名（ad-hoc sign）App 和每个 appex 后才通。
   - https://github.com/subarude15/storyteller-personal-reader/blob/HEAD/SIDELOAD.md
3. **Soma Rings（另一个真实侧载小组件项目）**
   - 同样做法：“The sideloader reads the entitlements it should request from the binary — an unsigned binary carries none, so the group would never be granted”，因此先 ad-hoc 签名再打包；运行时从 `ALTAppGroups` 找组名。
   - https://github.com/user445879785/kite-bay-otter-topaz/commit/79c252ce9db99e33bde9dc070d71587ce862e869
4. **PlumeImpactor 签名器文档（AltSign 同源流程，明确写 SideStore/AltStore）**
   - “If the binary declares app groups in its entitlements: extract group identifiers → append the team ID → ensure each app group exists → for SideStore/AltStore apps, write the app group list to the `ALTAppGroups` Info.plist key → assign all groups to the App ID.”
   - https://deepwiki.com/khcrysalis/PlumeImpactor/5.2-signing-system
5. **AltLoad HOW-IT-WORKS（isideload 的流程）**
   - “App IDs are registered for the main app and each extension… Then the app group `group.com.rileytestut.AltStore.<TEAMID>`”，`ALTAppGroups` 由 isideload 写入。
   - https://github.com/mirazbakis/altload/blob/HEAD/docs/HOW-IT-WORKS.md
6. **altsign-cli 能力表**：`app-groups` | App Groups | Free Account: **Yes**（只有 Associated Domains 等标 No，要付费）。
   - https://github.com/xhzq233/altsign-cli/blob/HEAD/README.md
7. **SideStore 自身的 issue #1616**：SideStore 的 App ID 流程里有 “legacy feature/app-group updates” 这一步，通过苹果的 JSON capability API 打开能力——说明 SideStore 的配给流程本身就处理 App Groups。
   - https://github.com/SideStore/SideStore/issues/1616
8. **TendiesWallpaper 的签名对照表**：SideStore / AltStore / Sideloadly 用免费 Apple ID 时 App Group 一栏都是 Yes。
   - https://tendieswallpaper.com/application/tendieswallpaper-ipa
9. **PrismLite（iOS 26 小组件项目）**：“When PrismLite is signed with a developer profile and App Groups are preserved, widgets function as intended. This includes free Apple ID signing, although users must ensure that entitlements are not stripped during the signing process.”
   - https://onejailbreak.com/blog/prismlite-ipa-icon-theming-ios-26/

## 为什么 PulseLoop 说“全剥离”

PulseLoop 发的是**完全未签名的包**（CI 里不签名，Mach-O 里没有 entitlements）。按 Silveran 的解释，AltStore/AltSign 是从二进制的签名里读要申请的能力——没签名就没东西可读，于是组从没被建过，小组件读不到数据。PulseLoop 把这个现象写成了“所有免费签名工具都会剥离”，但它没做 ad-hoc 携带 entitlements 这一步；Sideloadly 本身也以丢 entitlements 出名。所以 PulseLoop 的结论是“在它那个打包方式下观察到的结果”，不是免费账号的硬限制。

补充：苹果官方的 Supported capabilities 表（https://developer.apple.com/help/account/reference/supported-capabilities-ios/）这次抓回来时表格的勾选没渲染出来，没法直接引用；Expo 的文章称按苹果的表 App Groups 在免费账号下可用（https://expo.dev/blog/apple-developer-program-explained-free-vs-paid），算二手证据。

## 限制与风险（没验过的部分）

- **每 App 最多 3 个 App Group**（免费个人团队后端超过 3 个会静默拒绝，SideStore issue #782）。我们只需要 1 个，够用。
- **SideStore 0.7.0 在 iOS 27 上的实际行为没验过**：授予、改写、续签时是否连小组件一起续，都只有真机能证明。
- **7 天续签**：逻辑上是整包重签应连小组件一起续，但无逐字证据。
- **“拖进去”要先讲清楚**：iOS 小组件本身不能接受从桌面拖进来的 App；真实做法是在主 App 里做一个选 App 的界面（从内置的常用 App 列表里点选、或在 App 内拖动排序），选好分到哪个组，写进共享数据，小组件读出来跟着变。主 App 不能枚举手机上装了哪些 App，只能给一份常用 App 清单让用户挑。

## 原型必须改的三处（下次推代码前改好）

1. **加 entitlements 文件**：主 App 和小组件扩展各一份，声明 `com.apple.security.application-groups` = `group.com.xiaosubaozha.launcherwidget`（1 个组）。
2. **打包前 ad-hoc 签名**：工作流里 `xcodebuild` 编完后，用 `codesign --force --sign - --entitlements <对应文件>` 给 `.app` 和 `PlugIns/*.appex` 做临时签名（只为携带权限申请，安装时 SideStore 会重签），并断言签名里确实含有 `com.apple.security.application-groups`，没有就让构建失败。
3. **运行时解析组名**：App 和小组件都先读 `Bundle.main.infoDictionary["ALTAppGroups"]` 的第一个值，读不到再回退到字面量组名；共享数据用 `UserDefaults(suiteName: 解析出的组名)` 存取，失败时小组件回退到内置写死分组（优雅降级，不白屏）。

## 对“拖进去分类”的最终回答

- 技术上**能做**：证据链（AltServer 源码流程 + 两个真实项目 + 多个签名工具文档）比 PulseLoop 的单点观察更强；且 PulseLoop 的反例能用“未签名包没带权限申请”解释通。
- 但**现在不能打包票**：SideStore 在这台 iOS 27 手机上的实际表现、续签行为，都要等编出 .ipa、真机装上、看小组件能不能读到共享数据才算数。
- 退路已想好：如果组授不下来，小组件自动回退到内置写死分组，照样能用，只是不支持 App 里改分组。
