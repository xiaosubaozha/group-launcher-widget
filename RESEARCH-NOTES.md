# 分组启动器 — 别人踩过的坑（研究笔记）

研究时间：2026-12-02。只查公开资料，没改任何代码。项目背景：WidgetKit 大尺寸小组件 + 毛玻璃分组卡片 + 右侧分类切换条（`Button` + AppIntent）+ 点图标用 URL Scheme 打开别的 App + 主 App 里自己选 App 分组；App 和小组件之间用 App Groups 共享数据；Xcode 16.4 / macos-15 构建，目标 iOS 17.0，SideStore 侧载，手机 iOS 27。

每条分三类：**已验证的做法 / 别这么干 / 还没验证（要真机测）**。

---

## 1. App Groups + 共享 UserDefaults（主 App 写分组，小组件读）

### 已验证的做法
- 两边 target 的 entitlements 里写**同一个** group id；共享数据放一个两边 target 都编译的小文件里（比如 `SharedStore` 枚举，存 suiteName 和 key），用 `UserDefaults(suiteName:)` 读写；模型用 `Codable` 编码后存。
  - https://github.com/ingpoc/skills/blob/HEAD/widgetkit/references/widgetkit-advanced.md
  - https://medium.com/@pranjal.3vyas/building-home-screen-widgets-in-ios-with-widgetkit-and-swiftui-70a9d3fd4d49
- **先写数据，再请求刷新**（写完 `set` 再调 `WidgetCenter.shared.reloadTimelines(ofKind:)` 或 `reloadAllTimelines()`）；只在数据真变了的时候刷新。
  - https://fathomdev.io/notes/a-reload-budget-is-not-a-live-feed
  - https://medium.com/@wesleymatlock/tamaride-the-lightning-air-building-interactive-widgetkit-widgets-6fbcaa37d0ed
- 时间线策略用 `.never`：只返回一条当前数据，靠数据变化时主动刷新；`.atEnd`/`.after(date)` 是给定时变化准备的。
  - https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
- 刷新预算（Apple 官方文档）：每天约 40–70 次，每 15–60 分钟左右，**是请求不是保证**，超了就静默推迟；每个小组件实例各算各的预算；时间线条目之间至少隔约 5 分钟。**不计入预算的刷新**：App 在前台、正在播放音频/导航、**小组件执行了 App Intent（点按钮/开关）**、系统语言变化等。
  - https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
- 侧载关键点：**运行时读 `ALTAppGroups` 拿 group 名**（见第 2 节），读不到再回退到写死的 group 名。

### 别这么干
- 小组件里用 `UserDefaults.standard`，或者主 App 写 standard、小组件读 suite——两边是不同文件，**静默地各读各的**，小组件永远读到 nil。这是“小组件不更新”的头号原因。`@AppStorage("key")` 不带 `store:` 时也是读 `.standard`，主 App 界面都不会更新。
  - https://medium.com/@pranjal.3vyas/building-home-screen-widgets-in-ios-with-widgetkit-and-swiftui-70a9d3fd4d49
  - https://www.nativefirstapp.com/blog/appstorage-does-not-observe-what-you-think-it-does/
- 两边 entitlements 的 group id 写得不一样——小组件永远读 nil，且没有任何报错。
- 每次进前台 / 用定时器调 `reloadAllTimelines()`——预算 2–3 小时就烧光，之后小组件就停更，控制台只会写 "Timeline reload budget exhausted"。
  - https://fathomdev.io/notes/a-reload-budget-is-not-a-live-feed
- 小组件里做网络请求、或者 `getTimeline` 很慢；小组件扩展内存上限约 30MB，超了直接变空白，不报 crash。
- 小组件往共享 SQLite/SwiftData 里**写**数据——只读，别写，写坏了很难查。
- 忘写 `.containerBackground(for: .widget)`——iOS 17+ 必填，没写会在某些场景下黑底/空白。

### 还没验证（要真机测）
- SideStore 是不是真的把 `ALTAppGroups` 写进了小组件 appex 的 Info.plist（AltStore 那边有过只写主 App、漏了 appex 的 bug，iloader 2.3.6 才修好）。
- `UserDefaults(suiteName:)` 在 group 没授下来时返回 nil 还是返回一个空的 suite——只能靠真机打日志区分。
- `reloadTimelines(ofKind:)` 在真机上到底多快才生效；以及用户连续在主 App 里改好几组时会不会被预算推迟。

---

## 2. SideStore / AltStore + App Groups（免费 Apple ID，真机）

### 已验证的做法
- 侧载器**确实会改写 App Group 名**：`group.xxx` 注册成 `group.xxx.<TEAMID>`，并把改后的名字写进主 App **和每个 appex** 的 Info.plist 的 `ALTAppGroups` 数组里。App/小组件运行时先读这个 key，再回退到写死的名字。这是 Silveran Reader（2026-09 真机验证过）、Soma Rings、ReLoq 三个已发布项目都用的做法。
  - https://github.com/subarude15/storyteller-personal-reader/blob/HEAD/SIDELOAD.md
  - https://github.com/user445879785/kite-bay-otter-topaz/commit/79c252ce9db99e33bde9dc070d71587ce862e869
  - https://github.com/Quinton1110/ReLoq-Apple
  - 签名器代码层面：https://deepwiki.com/khcrysalis/PlumeImpactor/5.2-signing-system
- **构建前提（最关键）**：IPA 里的二进制必须**已经带 entitlements 签名**。侧载器是从 Mach-O 签名里读 entitlements 的；`CODE_SIGNING_ALLOWED=NO` 编出来的无签名包没有 entitlements，侧载器就永远不会创建 App Group。做法：CI 里用 `codesign --sign - --entitlements <文件>` 给主 App **和每个 `PlugIns/*.appex`** 做临时签名，然后断言签名里确实有 `com.apple.security.application-groups`，没有就让构建失败。
  - https://github.com/subarude15/storyteller-personal-reader/blob/HEAD/SIDELOAD.md
- 免费账号额度：10 个 App ID / 7 天，设备上最多 3 个活跃 App；**小组件扩展要多占一个 App ID**（也要多占一个 App Group）。
  - https://github.com/subarude15/storyteller-personal-reader/blob/HEAD/SIDELOAD.md
  - https://ios18apps.com/altstore-not-working-fix/
- 7 天续签会重签整个包（含扩展），但扩展的续签历史上出过 bug（SideStore issue #887，0.6.1 标记修好）；iloader 2.3.6 明确修了“extensions 里的 ALTAppGroups”。
  - https://wanderspoofer.com/blog/sideloaded-apps-expire-7-days/
  - https://opennavo.com/apps/iloader/versions?size=24

### 别这么干
- 直接发无签名的 IPA——侧载器无 entitlement 可读，group 永远授不下来。
- 只写死 group 名——重签后真实容器是 `group.xxx.<TEAMID>`，写死就读到空容器，小组件空白。
- entitlements/Info.plist 里留没展开的 `$(APP_GROUP_ID)` 变量——无签名打包不会展开，要写死字面量。
- 在侧载目标上用 Keychain Access Groups——用默认 keychain，别加。
- 拿“续签成功了”当“entitlement 还在”的证据：SideStore issue #1616 证明，续签成功 + profile 里有 capability ≠ 装好的 App 真有 entitlement；要直接验装好的 App（比如 `containerURL(forSecurityApplicationGroupIdentifier:)` 非空、小组件真显示出数据）。
  - https://github.com/SideStore/SideStore/issues/1616
- 随便改 bundle ID——每个新 bundle ID 烧一个每周额度，删 App 也不会恢复。

### 资料打架的地方（都要真机验）
- **“免费 Apple ID 根本不能用 App Groups” vs “AltStore 下能用”**：PulseLoop 等几个项目说免费账号会被剥掉 entitlement、小组件坏掉；Silveran Reader / Soma Rings / ReLoq 说按“临时签名 + 运行时读 ALTAppGroups”的做法能用。调和判断：说“不能”的那派走的是默认路径（无签名包、或 Sideloadly/Feather 这类会剥 entitlement 的工具、或写死 group 名）；说“能”的那派多做了两步。**两边都别全信，以我们这台真机上的 SideStore 安装结果为准。**
  - 不能派：https://github.com/saksham2001/pulseloopios/blob/HEAD/docs/getting-started/sideloading.md
  - 能派：https://github.com/subarude15/storyteller-personal-reader/blob/HEAD/SIDELOAD.md
- **小组件算不算 3 个活跃 App 名额**：两个项目说算（Silveran、MAPAY）；Apple 的说法只写“3 个 App”，没提扩展。按最紧的算：SideStore（1 个）+ 我们的 App + 小组件 = 已到上限，再装别的侧载 App 可能要先停掉一个。
  - https://github.com/tomaspessagno/mapay/blob/HEAD/AGENTS.md

### 还没验证（要真机测）
- **SideStore 本身**（不只是 AltStore）在 iOS 27 + 免费 ID 上能不能正确把 `ALTAppGroups` 写进 appex——现有证据都是 AltStore 那边的。
- 7 天续签时 appex 是不是真的被重签、group 还在不在；只重装能不能修。
- SideStore 自己过期/续签会不会影响我们这个 App 的 group。

---

## 3. 点小组件图标打开别的 App（Link vs 中转）

### 已验证的做法
- 用 `Link(destination:)`（大尺寸小组件可放多个）或 `.widgetURL(_:)`（单个目标）。Apple 文档说 Link 是给“打开 App”这个交互准备的；`Button`（包括带 intent 的）应该做“比打开 App 更多”的事（比如切换分类），别拿 Button 当启动器。
  - https://developer.apple.com/documentation/widgetkit/linking-to-specific-app-scenes-from-your-widget-or-live-activity
  - https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
- 已上架的 App 就是这么干的：WidgetLink 的 App Store 页面写明“支持任何 URL，包括各 App 的 URL Scheme，可以用小组件启动任何 App”；Widgetsmith、Widgy 也都宣传能启动 App。
  - https://apps.apple.com/ng/app/widgetlink-url-quick-launch/id1533331558
- **直接 `Link` 到第三方 scheme（比如 `weixin://`）不需要 `LSApplicationQueriesSchemes` 白名单**：白名单只管 `canOpenURL` 的返回值，`openURL` 本身不受限；小组件的 `Link` 根本不调 `canOpenURL`，由 iOS 自己按 scheme 路由。
  - https://mas.owasp.org/MASTG/knowledge/ios/MASVS-PLATFORM/MASTG-KNOW-0079/
  - https://firebase.google.com/docs/ios/troubleshooting-faq
- 中转做法（备用方案）：小组件 `Link` 到自己的 scheme（`launcher://open?target=…`）→ 主 App 的 `onOpenURL` 收到 → 调 `open(target)`，失败时可跳转 App Store。`canOpenURL` 只能查已声明的 scheme（上限 50 个，有一家厂商文档说 iOS 27 链接后降到 25 个，未经 Apple 文档证实），用户自选的 App 不可能提前声明完，所以中转里**不要依赖 `canOpenURL` 预判，要直接 `open` 并看 completion 结果**。
  - https://www.w3tutorials.net/blog/how-to-add-buttons-to-a-ios-14-widget/
  - https://codemia.io/knowledge-hub/path/launch_an_app_from_within_another_iphone
- iOS 18 的 `OpenURLIntent`（`Button(intent:)` 路线）**只接受 universal link，不接受 `weixin://` 这类自定义 scheme**——别想拿 intent 去打开目标 App。
  - http://onmyway133.com/posts/how-to-open-app-with-control-widget-on-ios-18/

### 别这么干
- 小组件里写 `UIApplication.shared.open` / `onTapGesture` / 不带 intent 的 `Button`——小组件里这些都不执行，只有 `Link`、`widgetURL`、`Button(intent:)` 能响应点击。
- 拿 `canOpenURL` 判断用户自选的 App 装没装——没声明的 scheme 永远返回 false，哪怕装了。
- 假设各家 scheme 稳定：`weixin://`、`taobao://` 都是厂商没公开的约定，随时可能改路径，每个目标 scheme 都要在真机上实测。
- 上架 App Store 的话有审核风险（4.2.2“别主要是一堆链接”、4.2.3“不依赖装别的 App 也能用”）；但我们是 SideStore 侧载，审核不适用。

### 还没验证（要真机测，最重要）
- **直接 `Link` 到 `weixin://` 是直接打开微信，还是先闪一下我们的主 App？** 公开资料里没人写过第三方 scheme 的 `Link` 在真机上的表现；2014 年 Launcher 的妥协方案和个别教程说的“会短暂打开主 App”都是指中转路径。真机测试：点图标，看主 App 有没有出现。
- **目标 App 没装时点一下会怎样？** 没有资料写过小组件场景；推测是静默无反应（`Link` 没有 completion 回调，没法接 fallback）；中转方案则可以跳 App Store。真机测试：故意点一个没装的 App 的图标。
- iOS 第一次从小组件 `Link` 打开第三方 scheme 时会不会弹确认框（类似 Safari 的“在…中打开？”）。
- Widgetsmith/Widgy 内部到底是直连还是中转——没公开，别拿它们当证据。

---

## 4. 毛玻璃 / 透明效果

### 已验证的做法
- iOS 17+ 必须写 `.containerBackground(for: .widget)`，不写会显示“Please adopt containerBackground API”占位、布局也会坏。
  - https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background
- **毛玻璃的正确配方：外层 `.containerBackground(.clear, for: .widget)` + 里层卡片用 `.ultraThinMaterial`**（再加一点白色描边/低透明度白色渐变）。`.ultraThinMaterial` 是最薄的系统材质，透出的壁纸颜色/模糊最多，自动适配深浅模式和“减弱透明度”。
  - https://iifx.dev/en/articles/460243430/beyond-containerbackground-advanced-glassmorphism-in-swiftui-widgets
  - https://code-examples.net/en/q/4c14718/troubleshooting-glass-effects-how-to-replicate-the-ios-26-homekit-widget-style
- 真正透出来的是**模糊后的壁纸**，不是没模糊的原壁纸；用户在 iOS 26/27 选了系统级“透明（Clear）”桌面风格时，系统会自己把容器背景换成 Liquid Glass、用 `accented` 模式重渲染——那时玻璃效果是系统给的，不是我们的代码。
  - https://liquidglassdesign.com/blog/liquid-glass-widgets
  - https://www.aquariumwidgets.app/blog/transparent-widgets-iphone
- **要按“背景会被拿掉”来设计**：读 `@Environment(\.showsWidgetContainerBackground)` 和 `@Environment(\.widgetRenderingMode)` 做分支；文字可读性不能依赖自己的容器背景（StandBy、锁屏 `vibrant` 模式、透明/着色桌面都会拿掉它）。`accented` 模式下内容会被染成白色、不透明图片会被压平成一个白色形状；想保住图片颜色要给图片加 `.widgetAccentedRenderingMode(.desaturated)` / `.fullColor`（iOS 18+，iOS 17 目标要 `#available` 包起来）。
  - https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background
  - https://developer.apple.com/documentation/widgetkit/widgetaccentedrenderingmode
- 唯一能做出“真透明（不模糊）”的老办法是**壁纸对位图**：截一张空桌面的图，按小组件位置裁剪当背景（Scriptable、Widgetsmith 都是这么干的）。但这是备用方案，不是主方案（见下）。

### 别这么干
- 根 VStack 上再加 `.background(...)`，跟 `.containerBackground` 打架，出来一坨不透明的东西；背景只能放 `.containerBackground` 里。
- **只写 `.containerBackground(.clear)` 就指望出毛玻璃**：`.clear` 只是去掉自己的底色，没有里层的 material，内容直接浮在壁纸上，既没模糊也看不清字。霜是里层 `.ultraThinMaterial` 给的，不是 `.clear` 给的。
- 指望 `.glassEffect()`：那是 iOS 26 的 API，Xcode 16.4（iOS 18.5 SDK）里根本编不过；而且在 WidgetKit 里系统经常为了可读性/性能把它覆盖掉。
- 用颜色做层级/含义：透明/着色模式下全变白，WWDC25 的例子里照片+渐变直接变成一块看不懂的白块。
- **把壁纸对位图当主方案**：用户一移动小组件、换壁纸、切深浅色壁纸、改图标大小，假象立刻破（iOS 18 改过小组件位置和大图标模式，iOS 18.1 在 iPhone 16 Pro/Max 上又改了一次，逼用户重做透明背景）。
  - https://www.aquariumwidgets.app/blog/transparent-widgets-iphone
- 画一张不透明卡片去跟玻璃打架。

### 资料打架的地方
- “`.containerBackground(.clear)` ≈ 透明背景”（codestudy.net）vs “iOS 不允许 100% 透明背景”（iifx.dev、aquariumwidgets.app）。调和：`.clear` 只是去掉自己的底色，系统会在后面画自己的面；壁纸只有**透过 material 模糊**或**透过系统 Clear 模式**才能看到，永远不是没模糊的原壁纸直接露出来。
  - https://www.codestudy.net/blog/widget-on-ios-17-beta-device-adopt-containerbackground-api/
  - https://iifx.dev/en/articles/460243430/beyond-containerbackground-advanced-glassmorphism-in-swiftui-widgets

### 还没验证（要真机测）
- 小组件变“灰盒子”的原因：有博客说是低电量模式（iOS 26 关复杂渲染），有博客说是“减弱透明度”或没写 `.containerBackground(.clear)`——都不是 Apple 文档。真机上开关低电量模式 / 减弱透明度各测一次。
- `.ultraThinMaterial` 在 iOS 27 真机上到底能不能透出彩色壁纸的模糊，还是只是一块平的半透明灰。
- iOS 27 设置 → 外观 → Liquid Glass 滑块两端 + 亮/暗壁纸下的实际效果。
- iOS 27 小组件圆角约 28.7pt（有资料说是 86/3 pt）；卡片圆角如果写死 20pt，在 iOS 27 上可能跟小组件自己的圆角对不上，要看真机截图。
  - https://docs.awaitwidget.com/guides/design

---

## 5. 交互式小组件（Button + AppIntent，iOS 17+）

### 已验证的做法
- **只做分类切换这种“点一下、改个值”的交互，用普通 `TimelineProvider` + `Button(intent:)` 就够了**；`AppIntentTimelineProvider` 是给“长按 → 编辑小组件 → 选设置”这种可配置小组件准备的，我们不需要那个配置面。
  - https://medium.com/@wesleymatlock/tamaride-the-lightning-air-building-interactive-widgetkit-widgets-6fbcaa37d0ed
  - 注意：另一份技能文档的建议正相反（“拿不准就用 AppIntentTimelineProvider”），我们的场景（分类在小组件里点 pill 切换，不走编辑界面）更符合前者；先按普通 `TimelineProvider` 做。
  - https://github.com/jakeintech/claude-ios-skills/blob/HEAD/skills/ios-widget/widgetkit.md
- **intent 文件要同时加进主 App target 和小组件 target**；`@Parameter` 必须预填好值（比如分类 id），再给一个空 `init()`。小组件不会像 Siri 那样帮你解析参数。
  - https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
- **`perform()` 在小组件扩展进程里跑；写完共享数据、`await` 它、再返回——系统会在你返回后自动重载时间线**，不需要自己再调一次 `reloadTimelines`。这次重载**不计入每天 40–70 次的预算**。
  - https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
  - https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
- 锁屏上按钮是**不激活的**，要解锁后才能点。我们的 widget 是桌面大尺寸，影响不大；以后加锁屏小组件才需要考虑。
  - https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
- `perform()` 要短、只做本地改值；错误要自己处理、别往外抛；别在里面做网络或重活。`Toggle` 会先乐观地更新 UI，`Button` 没有乐观状态，但“先写完再返回”的顺序同样适用。
  - https://blakecrosley.com/blog/ios-26-widget-and-control-surface

### 别这么干
- 以为点击是在主 App 进程里跑代码——**默认在小组件扩展进程里跑**；只有 `openAppWhenRun == true` 或 LiveActivity/音频等 intent 才在主 App 进程跑。MealPrepPro 当年就栽在这上面：他们只在主 App 里的数据库，小组件根本看不到。
  - https://andreaskambanis.com/p/how-we-built-mealpreppro-interactive
  - 注意：一篇 2023 年的文章说“App 在运行时 intent 就在 App 里跑”，这跟**现在的 Apple 文档冲突**，那篇是 iOS 17 测试版时期的说法，已过时，别按它设计。分类切换要改的状态必须放在共享 App Group 里，扩展进程能读到。
- 用 `Button` 只是为了打开 App——Apple 的规矩：想打开 App 用 `Link`；Button 要做“比打开 App 更多”的事。我们现在的设计正好符合：pill 是 `Button(intent:)`（切换分类，留在小组件里），图标是 `Link`（打开别的 App）。
- `perform()` 里写数据不 `await` 就返回——系统一返回就重载时间线，provider 读到的还是旧数据，分类切换看起来“没反应”。这是最容易出的 bug。
- 在 `perform()` 里抛错、不处理错误——小组件显示旧状态，还没有任何提示。
- 指望小组件里能弹 `.sheet`/`.alert`、做导航——不行，交互必须是自包含的。

### 还没验证（要真机测）
- 系统在 `perform()` 返回后的重载在 **iOS 17.0** 上是不是立刻、可靠（MealPrepPro 的“时灵时不灵”就是 iOS 17 测试版时期的报告，没人再验证过正式版）。测试：点 pill，数几秒后小组件变分类；主 App 开着和彻底杀掉两种情况都测。
- 如果自动重载不稳，在 `perform()` 里再补一次 `reloadTimelines(ofKind:)` 有没有帮助——Apple 说没必要，教程里有人这么写；先当备用方案，别当默认。
- 连续快速点 pill 会不会被合并/限速（intent 触发的重载不计预算，但没人量化过 intent 本身的执行频率限制）。我们的 pill 是设绝对值（选某个分类），不是加减，所以设计上是安全的。

---

## 6. Xcode 16.4 / 目标 iOS 17.0，跑在 iOS 27 上

### 已验证的做法
- **SDK ≠ 最低系统版本**：用 iOS 18.5 SDK（Xcode 16.4 自带，Swift 6.1）构建、最低版本保持 iOS 17.0，是标准做法，合法。App Store 的 SDK 强制要求（2026-04-28 起要 iOS 26 SDK）只管“用什么编”，不管“最低跑在哪”；而且我们是 SideStore 侧载、不走 App Store Connect，那个期限根本不适用。
  - https://github.com/auerbachb/still-point/issues/57
  - https://innovalogic.in/blog/apple-s-ios-18-sdk-requirement-a-developer-s-guide-to-what-s-next
- `macos-15` 的 GitHub Actions 镜像默认就是 Xcode 16.4，但**没有 iOS 17 模拟器、没有 iPhone 15 模拟器**（只有 iOS 18.5–26.2 的运行时）。别写死 `iPhone 15, OS=17.5` 这种 destination，会直接失败；Xcode 版本要显式固定（比如 `DEVELOPER_DIR: /Applications/Xcode_16.4.app/Contents/Developer`），模拟器用镜像里有的机型（比如 iPhone 16）。
  - https://github.com/4moda/photo-layout/issues/90
- **iOS 17 编的小组件在 iOS 26/27 上能跑**，没找到“直接坏掉”的报告；变的是呈现方式不是兼容性：用户选了 Clear/Tinted 桌面风格时，系统会拿掉容器背景、用 `accented` 模式重渲染，失败表现是视觉上的（白块、看不清），不是 crash。WWDC25 原话：“Plain widgets need no changes, but widgets that use photos or brand colors break.”
  - https://wwdc-quick-look.swiftgg.team/en/articles/wwdc2025-278/
  - https://liquidglassdesign.com/blog/liquid-glass-widgets
- 交互式小组件（`Button` + AppIntent）就是 iOS 17 的 API，目标 17.0 不需要再包 `#available`。
- **iOS 17.0 这个下限是对的，升到 18 没什么赚的**：这个设计能从 iOS 18 拿到的只有 `.widgetAccentedRenderingMode(_:)` 和 `containerBackgroundRemovable` 的改进，而且 iOS 17 目标下用 `#available(iOS 18, *)` 包一下也能用。iOS 26 的 API（`.glassEffect`、Liquid Glass、`WidgetPushHandler` 推送刷新）Xcode 16.4 里根本没有，要 iOS 26 SDK / Xcode 26 + `macos-26`  runner 才行——**只升目标版本解锁不了它们，要升 SDK 才行**。
  - https://developer.apple.com/documentation/widgetkit/widgetaccentedrenderingmode
- 小组件尺寸是固定档位（小约 170×170pt、中约 360×170、大约 360×360），`preferredContentSize` 已废弃；布局要自适应（GeometryReader/弹性网格），别写死像素。
- 小组件扩展内存上限约 30MB，超了静默变空白。图标解码要小（比如上限 400×400、压缩过），层级要精简。
  - https://github.com/lewlian/widgy/blob/HEAD/.planning/research/PITFALLS.md

### 别这么干
- 以为 `macos-15` 上有 iOS 17 模拟器；也别把“模拟器上通过”等同于“iOS 17 上验证过”。这个项目唯一的验证就是这台 iOS 27 真机。
- 不加 `#available` 就用 iOS 18+ 的 API（比如 `.widgetAccentedRenderingMode` 是 iOS 18.0+）；更别把 iOS 26 的示例代码（`.glassEffect`、`.liquidGlass`、`.foregroundStyle(.vibrant)`）抄进来——iOS 18.5 SDK 里没有这些符号，构建直接失败。
- 指望 iOS 27 的超大尺寸（4×6）：目前只有苹果自家少数 App 提供，对应 family 要 iOS 27 / visionOS 26，用 iOS 18.5 SDK 声明不了。按大尺寸（2×2）做上限。
  - https://docs.awaitwidget.com/guides/design
- 没事就去追 Xcode 26 / `macos-26`：除非明确要用某个 iOS 26 API，否则别动；那是另一回事，不是免费升级。
- 拿模拟器判断玻璃/材质效果：模拟器渲染不了真实壁纸的折射，小组件在上面看起来发暗/发糊；以真机为准。
  - https://iifx.dev/en/articles/460270321/ios-26-widget-development-from-solid-black-to-liquid-glass-materials

### 还没验证（要真机测）
- “没找到坏掉的报告” ≠ “不会坏”：大多数写报告的开发者都用最新 SDK 编。iOS 18.5 SDK 编 + iOS 17 目标 + SideStore 重签 + iOS 27 运行，这个组合没有任何公开测试报告。**第一次装到 iOS 27 手机上，本身就是验证。**
- SideStore 重签会不会跟 WidgetKit 的什么东西冲突（App Groups 改写、扩展 bundle ID）——没找到资料写这个。
- 侧载后、重签/重装之后，小组件里的 `Button` + AppIntent 还能不能正常触发（intent 注册会不会丢）。
- iOS 27 除了超大尺寸和 Liquid Glass 滑块之外，有没有改小组件刷新预算、时间线行为、着色默认值——没找到面向开发者的 iOS 27 WidgetKit 更新说明。

### 结论：构建决策
- **保持目标 iOS 17.0、保持 Xcode 16.4 / `macos-15`**。对一台 iOS 27 的手机来说这是正确的下限，升目标到 18 拿不到这个设计需要的 API；只有以后明确要用 `.glassEffect` 这类 iOS 26 API 时，才单独考虑升 SDK（Xcode 26 / `macos-26`）。
- **毛玻璃就用已验证的配方**（`.containerBackground(.clear)` + 里层 `.ultraThinMaterial` 卡片），再准备一套 accented 模式下的布局（白字、不靠颜色区分、图标去色/全彩的决定），然后在真机上对着亮壁纸、暗壁纸、Clear 模式、玻璃滑块两端逐一验证——模拟器不算数。

---

## 真机验收清单（第一次装上后逐项打勾）

1. 装完打开主 App 选几个 App 分组，小组件里出现同样内容（App Groups 真通了）。
2. 点右边 pill 切换分类，小组件立刻变（`perform()` 写共享数据 + 自动重载）。
3. 点图标：目标 App 直接打开、主 App 没闪出来；点一个没装的 App 的图标，看是静默无反应还是有提示。
4. 毛玻璃：亮壁纸 / 暗壁纸 / Clear 模式 / 玻璃滑块两端，各看一次；开关低电量模式和“减弱透明度”，看会不会变灰盒子。
5. SideStore 续签一次后，小组件数据还在、分类切换还能用。
6. 杀掉主 App 再点 pill，还能不能切换。
