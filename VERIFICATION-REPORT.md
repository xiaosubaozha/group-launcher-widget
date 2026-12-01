# 核查报告：MoYo 风格分组启动器小组件 App，走 SideStore 免费安装

核查时间：2026-12-02 凌晨
核查方式：公开资料核查 + 最小原型实写 + 本地结构校验。没花钱，没登录任何账号，没碰用户手机，没问用户要任何密码/密钥。

## 总结论（一句话）

**这条路能走通一半：免费编译和免费安装都没有硬墙，静态分组小组件在技术上可行；但编译还没跑起来（建不了仓库），真机安装和真机表现一个都没验过，所以不能说“成了”。**

- 能确定的：GitHub Actions 免费编未签名包、SideStore 重签安装、组件内切换分类、点图标开 App 的机制、小组件本身不需要 App Groups。
- 没验过的：Actions 编译日志（卡在建库）、SideStore 在他手机上装这个包、小组件在 iOS 27 真机上的实际表现、3 个 App 上限和 7 天续签对小组件扩展的影响、SideStore 在 iOS 27 上的兼容性。

---

## 关口 1——免费 Mac 编译：✅ 通过

| 子项 | 结论 | 证据 |
|---|---|---|
| 公开仓库 + 标准 macOS runner 免费 | 通过 | GitHub 官方计费文档：“The use of standard GitHub-hosted runners is free: In public repositories”（注意：官方没写“无限分钟”，不要当官方原话引用；大号 runner 在公开仓也要收费）https://docs.github.com/en/billing/concepts/product-billing/github-actions |
| 当前 runner 镜像与 Xcode | 通过 | macos-14 已于 2026-11-02 退役；当前 macos-15（默认 Xcode 16.4）和 macos-26（默认 Xcode 26.6）；能编 SwiftUI + WidgetKit，但要显式选 Xcode 版本。https://www.devopsness.com/blog/github-actions-macos-14-retirement |
| 不签名编译 | 通过 | `CODE_SIGNING_ALLOWED=NO` 是已有项目的常规做法，AltStore 在安装时重签整个包（含小组件扩展）。https://github.com/lebe-dev/turboist/blob/HEAD/docs/deploy-ios.md |
| .app 打成 .ipa | 通过 | `mkdir Payload && cp -R <App>.app Payload/ && zip -r <App>.ipa Payload`。https://testingbot.com/support/app-automate/xcuitest/build-testsuite |

**没验过的一点**：runner 上最高只查到 Xcode 26.6，没查到 Xcode 27 / iOS 27 SDK。原型部署目标是 iOS 17.0，用 Xcode 16.4 编出的包一般能在 iOS 27 真机上运行；若必须用 iOS 27 SDK 才编得出来，则没验过。

---

## 关口 2——签名和安装：⚠️ 安装通过，动态同步没通过

| 子项 | 结论 | 证据 |
|---|---|---|
| SideStore 装未签名 .ipa、手机上用免费 Apple ID 重签 | 通过 | 这是侧载的标准路径，多个项目明确写“发布未签名 .ipa，AltStore/SideStore/Sideloadly 在安装时用用户自己的 Apple ID 重新签名”。https://github.com/darkpandawarrior/Gaddi/blob/HEAD/docs/SIDELOADING.md ；https://github.com/saksham2001/pulseloopios/blob/HEAD/docs/getting-started/sideloading.md ；SideStore 官方文档（安装后在 My Apps 里点“7 DAYS”刷新）：https://github.com/sidestore/sidestore-docs/blob/HEAD/docs/installation/install.mdx |
| 小组件扩展要单独 Bundle ID / App ID | 通过（共 2 个） | App 本体 + 小组件扩展共 2 个 App ID。Turboist 在免费账号下占 2 个 App ID。https://github.com/lebe-dev/turboist/blob/HEAD/docs/deploy-ios.md ；https://blog.nativescript.org/add-home-screen-widget/ |
| 免费 10 个 App ID 够不够 | 通过 | 2 个 ≤ 10 个，用户还剩 9 个。但注册后 7 天内即使卸载也不释放额度。 |
| 3 个 App 上限里小组件算一个 App 吗 | 没验过（倾向不占） | 只查到两点：上限是“3 sideloaded apps”；扩展消耗 App ID 但整包算 1 个 App。没找到官方逐字表述。另：AltStore 本身占 3 个名额中的 1 个（多方一致）；SideStore 是否同样占 1 个未找到官方逐字表述，按同类推断占 1 个，即 SideStore 1 个 + 新 App 1 个 = 2 个，还剩 1 个名额。 |
| 7 天到期后续签，小组件一起续吗 | 没验过（逻辑上应一起） | SideStore 官方只写了点计数器刷新某个 App、续 7 天；AltStore 安装时重签“整个包（含小组件扩展）”。刷新本质是同一整包重新签名，推断应连小组件一起续，但无逐字证据。 |
| 免费 provisioning 支持 App Groups 吗 | **不通过** | PulseLoop 侧载文档逐字写明：“Free Apple IDs cannot provision App Groups. Every free-signing tool below (Sideloadly, AltStore, SideStore, Feather, ESign with a free cert) strips that entitlement at sign time”，结果是 Home Screen 小组件 Broken、Live Activity Broken。https://github.com/saksham2001/pulseloopios/blob/HEAD/docs/getting-started/sideloading.md ；https://codemia.io/knowledge-hub/path/test_ios_app_on_device_without_apple_developer_program_or_jailbreak |

**证据冲突（无法裁决）**：另有一个项目（Silveran Reader）的文档称 AltStore 实际授予了改写后的 App Group（记在 `ALTAppGroups` 里），小组件因此能读到数据。这与 PulseLoop“全部剥离、小组件坏掉”的说法直接冲突，说明免费侧载下 App Groups 的行为可能因工具/版本而异。

**应对（已在原型里落地）**：原型完全不用 App Groups——分组配置写死在小组件扩展自己的 bundle 里，分类切换状态存在小组件扩展自己的 UserDefaults 里（切换意图和小组件渲染都在同一个扩展进程里跑，共享同一份标准 UserDefaults；App Groups 只在“App 和小组件两个进程共享数据”时才需要）。代价：在 App 里改分组，小组件不会自动同步，要改代码重新发版才变。**“在 App 里改分组、小组件实时跟着变”（MoYo 风格的核心用法）在免费账号下没验过、证据冲突，是最大风险点。**

**没验过**：SideStore 在 iOS 27 上的兼容性（只查到 SideStore 稳定版在 iOS 26.4 有已知问题的一条社区记录）。

---

## 关口 3——小组件行为：⚠️ 2 项通过、1 项有条件、1 项部分受限

| 子项 | 结论 | 证据 |
|---|---|---|
| ① 组件内切换分类 | ✅ 通过 | `Button(intent:)` + AppIntent，不开宿主 App 就能改状态，苹果官方文档明确写“Widgets and Live Activities can include buttons and toggles to offer specific app functionality **without launching the app**”，且 `perform()` 返回后系统自动重载时间线。注意：按苹果文档，显式调 `WidgetCenter.shared.reloadAllTimelines()` 不是必需的触发器（原型里调了，算冗余/备用写法，无害）；小组件没有实时 `@State`，分类状态必须先写进共享存储、再由 `getTimeline` 读出来（原型就是这么做的）。https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities ；WWDC 2023 Session 10028；示例：https://www.wesleymatlock.com/ride-the-lightning-air-widgetkit-interactive-widgets/ |
| ② 点图标直接打开别的 App | ⚠️ 有条件通过，未完全验证 | `Link(destination:)` 的机制成立：苹果文档写“如果 interaction 的目标是 `Link`，系统用该控件里的 URL”；`Link` 文档写“SwiftUI opens a Universal Link in the associated app if possible”。但苹果文档只证明它用于打开“自己 App 的场景”/按 URL 内容分发，**没有一句话证明 `Link(destination: URL(string: "weixin://"))` 会直接打开微信**。间接实证（非官方）：App Store 已上架的 WidgetLink 明确宣传“Supports any URL including apps' URL schemes. This enables you to launch any app using widgets”（https://apps.apple.com/us/app/widgetlink-url-quick-launch/id1533331558），但它完全可能先打开自己 App 再转发，不能当作绕过证明。整个启动器小组件品类（Widgy 点按动作、Launcher、MoYo）都依赖这个机制，现实中就是这么工作的，但最终证明只能是真机实测。备选（同样没验过）：若实测发现会先闪一下宿主 App，可让宿主 App 做中转（`onOpenURL` 收到自家 scheme 后再 `UIApplication.shared.open(weixin://)`）。https://developer.apple.com/documentation/widgetkit/linking-to-specific-app-scenes-from-your-widget-or-live-activity ；https://developer.apple.com/documentation/swiftui/link |
| ③ 毛玻璃效果 | ✅ 通过（卡片级） | 小组件里用 `.ultraThinMaterial` 做毛玻璃卡片是标准 SwiftUI 写法，苹果 Material 文档写模糊效果“resembles heavily frosted glass”；小组件背景必须用 `.containerBackground(for: .widget)`。但**整块小组件“完全透明、与壁纸融为一体”的效果文档不保证**（苹果明确不鼓励 100% 透明）；iOS 26 起主推 Liquid Glass；低电量/减弱透明度设置下可能变灰实底（后两点来自第三方文章，未在官方文档逐字验过）。原型用 `.ultraThinMaterial` 做分组卡片 + `.containerBackground(.clear, for: .widget)`，卡片级毛玻璃没问题，整块透明效果待真机看。https://developer.apple.com/documentation/swiftui/material |
| ④ 硬限制 | 部分受限 | - 每天时间线刷新预算约 40–70 次/小组件，超了会被系统静默推迟；**好消息：点分类按钮触发的 intent 重载不计入预算**（苹果文档明确豁免“The widget performs an app intent”）；但宿主 App 主动调 `WidgetCenter.reloadAllTimelines()` 不在豁免清单里，按计入预算来设计，不要高频调用。- 时间线条目至少约 5 分钟间隔；重载是请求、不是保证。- 锁屏下按钮不可用，除非先解锁手机。- 只有 `Button`/`Toggle` 能交互，没有其他控件、没有闭包回调、没有实时状态；按钮数量没找到硬上限。- 现版文档说 `Link` 适用于 `accessoryRectangular`、`systemSmall` 及更大尺寸（旧资料多写小尺寸只能用 `widgetURL`）；原型用 `systemLarge`，不受影响。- 可交互小组件要 iOS 17+；用户是 iOS 27，没问题。- 没验过：目标 App 未安装时点图标的表现（应按“无回退、点之无反应”做最坏假设，需真机验）。https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date |

**原型里关于状态存储的说明**：切换意图把分类写进扩展自己的 `UserDefaults.standard`，再调 `WidgetCenter.shared.reloadAllTimelines()`；时间线提供方从同一份 `UserDefaults.standard` 读。意图和小组件渲染都在小组件扩展进程里，共享同一份磁盘上的偏好设置文件，所以不用 App Groups 也能工作。App Groups 只在“App 和小组件两个进程之间”共享数据时才需要，原型没有这种共享。补充：按苹果文档，意图完成后系统自动重载时间线，原型里显式调 `reloadAllTimelines()` 是冗余/备用写法，无害；且 intent 触发的重载不计入每日 40–70 次预算。

---

## 关口 4——最小原型 + 云端编译：⚠️ 原型已写好并本地校验，编译没跑成

### 原型内容（已写好，在 `~/workspace/widget-launcher-test/`，共 16 个文件）

- SwiftUI App（壳）+ WidgetKit 小组件扩展，部署目标 iOS 17.0
- 4 个分类（日常 / 工作 / 娱乐 / 出行）× 3 组 × 4 个 App，共 48 个图标位
- 毛玻璃分组卡片（`.ultraThinMaterial`）+ 右边竖向分类切换条（点一下切换整组）
- 点图标用 `Link` + URL Scheme 打开对应 App（微信、淘宝、京东、拼多多、抖音、高德等示例 scheme，另有 https 链接做对照）
- 分类切换用 `CategoryIntent`（AppIntent）+ 扩展内 UserDefaults，不用 App Groups
- GitHub Actions 工作流：macos-15 + Xcode 16.4，`CODE_SIGNING_ALLOWED=NO` 编未签名包，打成 `.ipa` 并上传为 artifact

### 本地校验结果（证据）

- `project.pbxproj`：46 个对象，全部引用都有定义、无重复、括号平衡，rootObject 指向 PBXProject；全部源文件路径存在（缺的两个是编译产物 `.app`/`.appex`，本应不存在）；工作流 YAML 解析有效。
- 本地没有 Swift 工具链，Swift 语法没验过——只能等云端编译验证。

### 卡住的地方：建不了仓库，编译没跑成

GitHub App 集成没有建库权限，两次尝试都返回：

- `create_repository` → `403 Resource not accessible by integration`（`POST https://api.github.com/user/repos`）
- `fork_repository`（octocat/Hello-World）→ 同样 `403 Resource not accessible by integration`

这是权限模型限制，不是操作失误：GitHub App 的 token 不能新建仓库。没有仓库就推不上去、跑不了 Actions 编译，**关口 4 目前的状态是“没验过”，不是“失败”**。

### 解开卡点只需要的一步（二选一）

1. 用户在 GitHub 网页上新建一个空公开仓库（约 1 分钟），并在 Muse GitHub App 的安装设置里勾选它；之后我就能推代码、跑编译、拿日志。
2. 或者父代理用浏览器登录他的 GitHub 建库。

代码已全部就绪，库建好就能推。

---

## 现在能不能在他手机上装？

**现在不能。** 缺一个公开仓库来跑编译，没有 .ipa 就没东西可装。

## 如果编译通过、安装也通过，他需要做什么

1. **SideStore 里导入 .ipa**：把编好的未签名 .ipa 发给他，他在手机上用“分享到 SideStore”导入，等 SideStore 用他的免费 Apple ID 签名安装。约几分钟。会占 2 个 App ID（还剩 9 个，够用）；3 个 App 上限方面，按推断 SideStore 1 个 + 新 App 1 个 = 2 个，还剩 1 个名额（未证实）。
2. **加小组件到桌面**：长按桌面 → 点 + → 搜“分组启动器”→ 选大尺寸放到桌面。
3. **使用**：点右边竖条切换分类，点图标直接打开对应 App。
4. **续签**：每 7 天在 SideStore 里点刷新续签一次（SideStore 自身到 2026-12-07 到期，先续 SideStore 本身）。
5. **注意**：分组和 App 是写死的；想换 App 要改代码重新发版。第一次装可能有问题（小组件在 iOS 27 真机上一次都没跑过），要做好调试几轮的准备。

## 仍然没验过的清单（按风险排序）

1. Actions 编译日志（卡在建库）
2. SideStore 在他手机上装这个未签名 .ipa 是否成功
3. 小组件在 iOS 27 真机上的实际表现：分类切换是否生效、点微信图标是否直达微信、宿主 App 是否闪现、未装目标 App 时点图标有何表现、毛玻璃效果与整块完全透明的效果
4. 3 个 App 上限里小组件扩展是否单独占名额
5. 7 天续签是否连小组件扩展一起续
6. SideStore 在 iOS 27 上的兼容性
7. App Groups 在 SideStore 下到底是剥离还是改写（证据冲突；原型已绕开，但“App 内改分组实时同步”仍做不了）
