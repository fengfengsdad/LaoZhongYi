# Changelog

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 规范，记录 **晴和（Fair）** 的各阶段功能演进与变更历史。

---

## [Unreleased] - develop

### Added (晴和 / Fair 正式 App Icon 与冷启动首屏动画)
- 在 [`AppIcon.appiconset`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json) 落盘「漫散晴空柔雾」方案（无透明通道 `1024×1024` 8-bit RGB PNG），完整适配 iOS 亮色（`AppIcon.png`）、深色（`AppIcon-Dark.png`）与系统色调（`AppIcon-Tinted.png`）三种桌面外观。
- 新增原生零闪白启动底色（[`LaunchBackground.colorset`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Resources/Assets.xcassets/LaunchBackground.colorset/Contents.json) + [`Info.plist`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Info.plist) `UILaunchScreen.UIColorName`）与冷启动首屏动画 [`FairLaunchSplashView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Views/Components/FairLaunchSplashView.swift)：复用「漫散晴空柔雾」图标配色呈现「柔雾初醒 → 停顿一息 → 雾散入晴」三拍呼吸过渡，并在 [`ContentView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/App/ContentView.swift)、[`MainTabView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Views/Home/MainTabView.swift) 与 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Views/Home/TodayTimelineView.swift) 中与天气/步数冷启动同步并行编排（首次进入建档时自动隐藏重复字标，支持系统减少动态效果无障碍适配）。

### Changed (正式品牌定名与工程更名：晴和 / Fair)
- 正式确定产品双语品牌名为 **晴和（中文）/ Fair（海外）**，并将全工程重命名为 `Fair`：
  - 目录与 Xcode 工程：`AuraLife/` → `Fair/`、`AuraLife.xcodeproj` → [`Fair.xcodeproj`](file:///Users/yiyi/Projects/LaoZhongYi/Fair.xcodeproj/project.pbxproj)、`AuraLife.xcscheme` → [`Fair.xcscheme`](file:///Users/yiyi/Projects/LaoZhongYi/Fair.xcodeproj/xcshareddata/xcschemes/Fair.xcscheme)、`AuraLifeApp.swift` → [`FairApp.swift`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/App/FairApp.swift)、Bundle ID 更新为 `com.yiyi.fair.app`；
  - 双语桌面显示名与系统权限文案：新增 [`InfoPlist.xcstrings`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Resources/InfoPlist.xcstrings)（简繁中文系统显示「晴和」，英文及海外系统默认显示「Fair」，并配置双语白话权限说明）；
  - 界面与文档同步：更新 [`OnboardingFlowView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/Fair/Views/Onboarding/OnboardingFlowView.swift) 序幕页品牌字标为 `晴和 · FAIR`，同步更新 [`GEMINI.md`](file:///Users/yiyi/Projects/LaoZhongYi/GEMINI.md)、[`docs/00-core-principles.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/00-core-principles.md)、[`docs/01-aura-orb.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/01-aura-orb.md) 与 [`docs/03-home-today.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/03-home-today.md)。

### Changed (重构「今日天时手札」并精简「我的」页位置感知)
- 重构 [`ContextEnvironmentSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/ContextEnvironmentSheet.swift) 为极轻单屏「今日天时手札」（仅由首页「此刻」左上角天时抬头展开）：移除开发测试期 4 城模拟预设、数据源标签、`hPa` 裸气压数字、硬编码「是否适宜室外游泳」以及拆分的双按钮，真正交叉用户体质底色（`UserConstitutionProfile`）与实时体感温湿度生成两句白话顺时建议，并配气候校准后的节气小语与底部一行极轻定位刷新/授权引导。
- 简化 [`ProfileAndSettingsView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/ProfileAndSettingsView.swift)、[`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift)、[`MainTabView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/MainTabView.swift) 与 [`WeatherContextService.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/Context/WeatherContextService.swift)：「我的」页将原「天气与节气感知」弹窗收口为纯粹的「位置自动感知」权限状态与一键同步；首页手札内点击刷新自动同步天气并静默微调未完成安排，无需二次手动重排；同步更新 [`docs/03-home-today.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/03-home-today.md) 与 [`docs/05-profile-and-settings.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/05-profile-and-settings.md)。

### Changed (全量二级抽屉与组件风格打通 · 晴空透雾宣纸统一体系)
- 统一底栏与首页提示组件至墨炭与无边界宣纸风格：调整 [`MainTabView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/MainTabView.swift) `.tint` 为墨炭色；将 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 晨间温差提示条与加载指示器，以及 [`PhaseFollowUpBannerCard.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/PhaseFollowUpBannerCard.swift) 重构为 `auraEditorialNote` 无框宣纸手札与柔和口语文案。
- 重构全部 9 个活跃二级抽屉为同源透雾宣纸抽屉（移除 `NavigationStack`、`AuraTheme.canvasBackground` 不透明底色、`AuraTheme.hairline` 硬边框与大绿/橙色按钮，统一右上角 `✕` 圆钮与墨炭胶囊，适度长度抽屉锁定单档自适应高度彻底消除上拉空白）：
  - 个人资料与气候提醒：[`ProfileSheetView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/ProfileSheetView.swift)、[`ContextEnvironmentSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/ContextEnvironmentSheet.swift)、[`NotificationSettingsSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/NotificationSettingsSheet.swift)（隐藏未填写冷启动指标与偏颇分值折线/柱状图，统一白话分组与边界表达）；
  - AI 引擎与日志：[`AISettingsSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/AISettingsSheet.swift)、[`AILogSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/AILogSheet.swift)；
  - 采集与临床问诊安全流程：[`TongueCaptureSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/TongueCaptureSheet.swift)、[`SymptomTriageSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/SymptomTriageSheet.swift)、[`AdjustmentDiffSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/AdjustmentDiffSheet.swift)、[`RedFlagWarningSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/RedFlagWarningSheet.swift)（保留完整第 0 层器质性红线警示、对应科室建议与误报覆写通道，升级为朱砂克制高亮与透雾质感）。

### Changed (「我的」页与「饮食参考」抽屉统一晴空宣纸风)
- 重构 [`ProfileAndSettingsView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/ProfileAndSettingsView.swift) 为与「此刻 / 调养」同源的晴空昼光天幕与无边框透雾宣纸手札体系（去系统大标题、去硬边框与彩色气泡）：将底层体质标签静默译为白话底色，移除冷启动默认的虚假身高/体重/BMI 与置信度数字，仅展示用户显式填写的资料；收口感知与深度工具及 AI 诊断入口，底部提供极轻「重新设定初始气韵」。
- 重构 [`DayOverviewSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/DayOverviewSheet.swift) 与 [`SwipeableActionCard.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/SwipeableActionCard.swift)：升级为 `.ultraThinMaterial` 透雾半屏底、统一右上角 `✕` 与水墨多日切换胶囊；卡片移除硬边框、分类徽章、教学提示小字与内嵌方框，改用 `0.5pt` 轻时间轴 + 宣纸卡片并保持左右滑动操作；同步落盘 [`docs/05-profile-and-settings.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/05-profile-and-settings.md)。

### Changed (「调养」页与阶段复盘页重构 · 晴空宣纸手札 + 延续云晶球)
- 重构 [`RegimenProgressView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/RegimenProgressView.swift) 为与「此刻」同源的晴空天幕与透雾宣纸手札体系（去系统大标题、去硬边框、去医院病历术语）：
  - **当下调养节奏**：用白话节律与 4 点水平微进度标（`先缓急 — 轻疏通 — 慢养底 — 顺时稳`）收口四阶段说明，轻点两拍原地晕开，底部提供「调整节奏 ›」轻入口；
  - **这阵子怎么吃最舒服**：移除「饮食红绿灯」与报警红胶囊，改为 `宜多吃` / `适量尝` / `先少碰` 三行顿号轻排（自动合并个人忌口）；
  - **近期气韵手记**：移除空洞的置信度打分柱状图与医案分段切换，将近期波动找回涟漪、阶段演变与微调记录融合为一条极简纵线手记；
  - **右下角云晶球延续**：在「调养」页延续同款 `52×52pt` 通透云晶球，轻点原地绽放 `CareConversationPopup`，承接节奏复盘、自然光拍舌象与长期调养对话。
- 同步重构 [`PhaseFollowUpSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/PhaseFollowUpSheet.swift) 为透雾半屏宣纸风（去医院术语、去大绿/橙按钮、动态内容高度锁定单档消除上拉空白），并落盘 [`docs/04-care-regimen.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/04-care-regimen.md)。

### Changed (云晶球原地 Pop-Up 朦胧浮层与找回指南紧凑贴合)
- 重构 [`QuickBalanceSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/QuickBalanceSheet.swift) 与 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift)：取消从底部升起的系统 `.sheet`，改为点击右下角云晶球后从右下角锚点（`anchor: .bottomTrailing`）原地弹簧绽放的朦胧悬浮 Pop-Up（同源云晶材质 + 前景微虚化 + 高度紧贴内容零空屏）；顶部一句白话说明让首次用户 1 秒看懂用途，快捷入口重构为分时段「想吃点 / 喝点」与「身体变化与调养」两组无边框轻胶囊，底部统一无边框水墨自由输入槽。
- 同步重构回执屏 [`BalanceGuideSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/BalanceGuideSheet.swift) 为同源透雾宣纸手札风格，并通过动态内容高度锁定单档自适应高度（移除 `.large` 拖拽档位），彻底消除上拉留出大片空白的问题。
- 扩充 [`AuraBalanceEngine.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AuraBalanceEngine.swift) 离线回应覆盖聚餐喝酒、受凉不适、零食与近期顺时调养等新增常用高频场景；同步更新 [`docs/03-home-today.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/03-home-today.md)。

### Changed (首页「此刻」极简减法、东方宣纸手札重构与右下角云晶球)
- 精炼 [`AuraBalanceEngine.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AuraBalanceEngine.swift) 全部气韵主文案至 11–13 字短诗句，并在 [`AuraOrbStageView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraOrbStageView.swift) 锁定优雅单行排版，彻底消除最后两字孤立转行；移除「轻点气韵看原因」冗余提示行，改为内嵌句尾微箭头。
- 重塑气韵归因与找平建议两张展开面板为透雾「东方宣纸手札」（`auraEditorialNote`）：去掉所有内部胶囊、彩色圆底徽章与实心黑按钮，改用杂志级三栏无框排印（仅偏离轴点缀气韵微光点）、单色细线水墨札记、笺末落款因果与低噪纯文字操作，并在 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 实现两张手札互斥展开与两拍「先开空间、再原地晕开」无穿帮动效。
- 将 [`NowFocusCardView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/NowFocusCardView.swift) 收起态升级为方案 A「无底色居中留白诗签」（`24pt` 淡墨横丝 + 浮空 `宜 · 建议句 ⌄`），彻底消除胶囊感。
- 改版 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift)：顶部天气与「饮食参考」去胶囊化改为浮空纯文字轻入口；底部全宽输入框收拢为右下角 `52×52pt` 通透云晶球按钮（`floatingBalanceOrb` + `CloudOrbButtonStyle`）；同步更新 [`docs/03-home-today.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/03-home-today.md)。

### Added & Changed (冷启动过渡、无边界云纸卡片与首页「此刻」极简重构)
- 为 [`OnboardingFlowView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Onboarding/OnboardingFlowView.swift) 新增「静谧序幕屏」呼吸开场与两段式平滑入场编排（先柔和退场序幕文案，再于 `AuraFieldState.smoothFrameTransitions` + `AuraPhaseClock` 阻尼过渡下由下向上顺滑推入第 1 屏）；Onboarding 各步卡片贴齐底部并按屏幕比例自适应限高，超出高度时增加可见滚动条、柔和渐隐底边与「上滑查看更多」轻提示；进入首页前统一收隐全部 Onboarding 引导字样至纯呼吸气韵，再由 [`ContentView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/App/ContentView.swift)、[`AuraOrbStageView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraOrbStageView.swift) 与 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 在完成初始天气/步数同步后再按气韵状态语 → 「此刻适合」浮笺与底部输入条的节奏错落淡入（同步跳过 Onboarding 刚拉取过的新鲜天气重复请求）。
- 升级共享卡片材质 `auraFrostedCard`（[`AuraOrbStageView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraOrbStageView.swift)）：彻底删除四周硬边框，改用 `.ultraThinMaterial` + 极淡乳白柔光与微弱扩散阴影的「无边界云纸悬浮」质感（同步统一至 Onboarding 卡片与首页浮胶囊）。
- 重构 [`NowFocusCardView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/NowFocusCardView.swift)：进首页默认收起为单句「此刻适合」浮笺；点击后平滑展开，去掉彩色分类徽章与二次折叠，仅保留白话做法、1 句因果与轻操作。
- 改版 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 底部入口为无边框柔雾「轻输入胶囊」（`想吃点啥，或记一下此刻状态…`），并同步去掉顶部胶囊描边与底部遮罩；落盘 [`docs/03-home-today.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/03-home-today.md) 并更新 [`docs/02-onboarding.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/02-onboarding.md)。

### Added & Changed (极简 3 屏动态气韵 Onboarding 重构)
- 落盘 [`docs/02-onboarding.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/02-onboarding.md) 规范文档：确立「仅问测不到但定底色 + 不问会踩雷」的准入铁律，并将身高体重、性别年龄、舌象/报告、通知与 API Key 等重配置项统一移出首次进入流程。
- 彻底重构 [`OnboardingFlowView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Onboarding/OnboardingFlowView.swift) 为 30–45 秒极简 3 屏体验：
  - 全程底层实时运行晴空漫散气韵场（`AuraDiffusedMistView`），第 1 屏点选怕冷怕热/清快发沉/精力底气时，背后天色、云雾与重心当场实时共振变化（零中医术语）；
  - 第 2 屏集中收口临床安全闸门、绝对忌口与就餐场景（点外卖 / 公司食堂 / 自己做饭，均支持快速跳过）；
  - 第 3 屏轻授权天气定位与本机 `CoreMotion` 步数感知，取消旧版初诊报告页，点击「看看此刻的气韵」直达首页；
  - 统一 3 屏字体层级、胶囊选项样式与水墨主色，同步引入 `AuraPhaseClock` 连续相位积分消除清沉/蓄能切换时的 Shader 加速跳变。

### Changed (晴空昼光无边界漫散气韵场与天色色彩哲学)
- 新增 `auraDiffusedMist`（[`AuraField.metal`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Theme/AuraField.metal)）与 `AuraDiffusedMistView`（[`AuraFieldView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraFieldView.swift)）：彻底去除硬球壳与棱角，落地「晴空昼光 + 无边界柔光气核 + 宽幅漫散柔雾」；建立无评判、无病态暗示的天色气象体系（`偏寒` 暮山蓝紫/鸢尾紫 ↔ `平和` 晴空晨光暖玉 ↔ `偏热` 晚霞蜜杏橘；`发沉` 通过重心明显下坠 + 江南烟雨薄阴 + 厚云纱裹光 + 慢流速清晰呈现）。
- 切换 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 与 [`AuraOrbStageView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraOrbStageView.swift) 正式首页至晴空昼光漫散气韵场与浅色磨砂卡片/TabBar，保留 [`AuraOrbPaletteGalleryView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Debug/AuraOrbPaletteGalleryView.swift) 调试台用于 `#if DEBUG` 实时调参；同步更新 [`docs/01-aura-orb.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/01-aura-orb.md) 规范文档。

### Added (产品宪章文档、三维物理气韵球与无手表被动感知)
- 在项目根目录新建 `docs/` 设计文档体系，落盘 [`00-core-principles.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/00-core-principles.md)（确立动态平衡产品定义与五大原则）与 [`01-aura-orb.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/01-aura-orb.md)（锁定 `寒↔热`、`清透↔发沉`、`蓄能↔饱满` 三轴推算与「玉质内核 + 水墨雾气外晕」视觉规范）。
- 新增 [`MotionActivityContextService.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/Context/MotionActivityContextService.swift)：基于 iPhone 本机 `CoreMotion` (`CMPedometer`) 被动感知白天连续久坐时长、近 2.5 小时步行疏通与今日累计步数负荷（无需 Apple Watch / HealthKit），并在 `project.pbxproj` 补齐 `NSMotionUsageDescription`。
- 扩展 [`WeatherContextService.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/Context/WeatherContextService.swift) 与 [`DailyContextSnapshot.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Models/DailyContextSnapshot.swift)：新增体感温度、露点温度、海平面气压（`hPa`）及 24 小时温差感知，并同步扩展 [`ContextEnvironmentSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/ContextEnvironmentSheet.swift) 城市模拟预设。

### Changed (通透黑玻璃气韵场 Metal Shader 与深色首页重构)
- 新增 [`AuraField.metal`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Theme/AuraField.metal) 与 [`AuraFieldView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraFieldView.swift)：以原生 SwiftUI + Metal `[[stitchable]]` `colorEffect` 实现「通透黑玻璃球 + 全屏无边界柔烟 + 冷暖明暗深色天幕」（去白圈、清透抛光玻璃配焦散亮弧与微弱色散 ↔ 发沉蒙雾磨砂）；一维管一事连续驱动 `寒↔热`（霜蓝 `#85B8E6` ↔ 月白珍珠 `#E8E3D6` ↔ 琥珀金 `#DFA65A` 色相与天幕冷暖）、`清透↔发沉`（玻璃通透度/磨砂度、柔烟上飘下坠与浓淡饱和度、重心微沉）与 `蓄能↔饱满`（内光明度、球体大小、呼吸张力、烟雾舒展范围与天幕空气光感），并支持低电量降帧（30fps）、后台/离页暂停与系统「减弱动态效果」降级。
- 重构 [`AuraOrbStageView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraOrbStageView.swift)、[`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 与 [`NowFocusCardView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/NowFocusCardView.swift)：首页统一深墨底，球体随滚动上移并牵引烟雾，离开后气韵退至屏幕两侧持续流动，前景卡片采用深色半透明磨砂底保证阅读清晰；同步更新 [`docs/01-aura-orb.md`](file:///Users/yiyi/Projects/LaoZhongYi/docs/01-aura-orb.md) 视觉规范与参考图。
- 升级 [`AuraVibeState.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Models/AuraVibeState.swift) 与 [`AuraBalanceEngine.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AuraBalanceEngine.swift)：将离散状态切换为连续三轴（`thermal: -1...1`、`clarity: 0...1`、`vitality: 0...1`）三层合成模型与 `AuraCausalFactor` 归因排序；同步统一 [`TodayTimelineView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift)、[`NowFocusCardView.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/NowFocusCardView.swift)、[`QuickBalanceSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/QuickBalanceSheet.swift) 与 [`BalanceGuideSheet.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/BalanceGuideSheet.swift) 文案为「动态平衡 / 消耗与找回 / 蓄能↔饱满」。

### Added (首页「气韵主舞台 + 此刻顺手 1 张卡 + 底部配平」极简重构)
- 新增 [`AuraVibeState.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Models/AuraVibeState.swift) 与 [`AuraBalanceEngine.swift`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AuraBalanceEngine.swift)：基于底层体质、阶段、实时温湿度与节气自然流动、昼夜时辰节律以及跨天 24 小时衰减的微行为喂养事件（如喝奶茶/吃火锅/没睡好/顺手完成），实时计算大白话气韵状态、享乐许可（`状态在线 · 可自在吃` / `微调可享` / `先回回血`）与三轴体感刻度（偏凉↔偏热、干爽↔发沉、省电↔满电）。
- 为 [`DailyContextSnapshot`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Models/DailyContextSnapshot.swift) 新增 `recentVibeEventsJSON` 与 `lastQuickMoodTag` 持久化字段，支撑跨日 24 小时气韵涟漪连续恢复与未来桌面/手表小组件数据共享。
- 新增 [`AuraOrbStageView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/AuraOrbStageView.swift)（去冗余按钮的极简会呼吸东方玉石光韵球）、[`NowFocusCardView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/NowFocusCardView.swift)（从「做菜食谱」升级为「此刻配平小笺」，围绕捏穴位/喝茶水/外卖点单/身体微动作四类零门槛小事，完成「顺手做了」可即时正向回稳气韵）、[`QuickBalanceSheet`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/QuickBalanceSheet.swift)（按需唤起的半屏配平抽屉：80% 一键场景胶囊 + 20% 单行 AI 输入与拍照）、[`BalanceGuideSheet`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/BalanceGuideSheet.swift)（区分事前点单外挂与事后即时拉回）与 [`DayOverviewSheet`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/DayOverviewSheet.swift)（右上角收口全天饮食与起居参考）。
- 在 [`ProfileAndSettingsView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/ProfileAndSettingsView.swift) 新增「按需开启功能」开关（默认关闭首页「阶段性复诊调整提醒」，仅在用户需要周期调理时展示）。
- 在 [`AIStructuredModels`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIStructuredModels.swift)、[`AIStructuredSchemas`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIStructuredSchemas.swift)、[`AIPromptBuilder`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIPromptBuilder.swift) 与 [`AIService`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIService.swift) 新增 `auralife_balance_guide` 结构化配平能力；在 [`DietaryAdaptationHelper`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/Context/DietaryAdaptationHelper.swift) 新增外卖品类词与备注生成。

### Changed (首页去清单化与交互降噪)
- 彻底重塑 [`TodayTimelineView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 与 [`MainTabView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/MainTabView.swift) 首屏为「此刻」气韵主舞台；智能路由日常享乐/外卖/疲惫走「配平小笺」，急症不适与红线仍完整受底层三层临床漏斗守护。
- 升级 [`QuickCheckInBar`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Components/QuickCheckInBar.swift)：左侧相机入口升级为「自然光拍舌象（带质检）/ 拍餐食或选图」菜单，快捷词改为 `想喝奶茶` / `中午点外卖` / `想吃火锅烧烤` / `昨晚没睡好` 等真实场景，点击先填入输入框防误触。

### Removed
- 彻底移除 HealthKit 与 14 天生理基线功能：删除 `HealthKitSyncService.swift`，清理 `DailyContextSnapshot`、`AISnapshotContext`、`AIPromptBuilder`、`AIService`、`LocalContextPlanner`、`OnboardingFlowView`、`ContextEnvironmentSheet`、`TodayTimelineView` 与 `ProfileAndSettingsView` 中的相关数据字段、提示词与 UI 入口，并从 `project.pbxproj` 移除 `NSHealthShareUsageDescription`。
- 彻底移除 App 内语音录音/转写能力：删除 `SpeechDiagnosisService`、`SpeechRecordingIndicator`，清理 `QuickCheckInBar` 麦克风按钮与录音态、`OnboardingFlowView`「闻诊语音口述」卡片，以及 AI 链路中的 `voiceTranscript` / `acousticSummary` 参数。
- 从 `project.pbxproj` 移除 `NSMicrophoneUsageDescription` 与 `NSSpeechRecognitionUsageDescription`；口述输入改由系统键盘听写兜底，降低建档权限摩擦与 `AVAudioEngine` 崩溃风险。

### Added (P0 临床安全闸门、跨日自动续排与状态协同)
- 新增第 0.5 层「临床安全闸门」：为 [`UserConstitutionProfile`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Models/UserConstitutionProfile.swift) 新增 `gender`、`ageRange` 与 `healthSafetyFlags`（支持 SwiftData 轻量迁移），覆盖备孕/孕哺期、生理期、控糖/高血糖、痛风/高尿酸、胃酸反流/胃溃疡、高血压与正在服药；同步接入 [`OnboardingFlowView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Onboarding/OnboardingFlowView.swift)、[`ProfileSheetView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/ProfileSheetView.swift)、[`ProfileAndSettingsView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/ProfileAndSettingsView.swift) 与 [`AIPromptBuilder`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIPromptBuilder.swift)。
- 新增 [`RegimenCoordinator`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/RegimenCoordinator.swift) 统一调度服务：
  - **跨日冷启动/前台唤醒自动续排**：在 [`TodayTimelineView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/TodayTimelineView.swift) 检测到次日无今日快照时自动沿用当前阶段生成今日 5 项顺时安排并同步温和通知，避免展示昨日已勾选旧卡；
  - **晨起气候突变感知**：跨日拉取实时天气后若监测到降温 `≥5°C`、升温 `≥6°C` 或转雨雪大风，仅自动微调未完成卡片并弹出可关闭的晨起顺时提示条；
  - **画像修改联动刷新**：在 `ProfileSheetView` 修改忌口、就餐场景、安全闸门或兼症后，弹窗询问一键刷新今日未完成安排（保留已完成记录）；
  - **统一复诊转段逻辑**：将原先在 `TodayTimelineView` 与 `RegimenProgressView` 重复维护的 `applyPhaseTransition` 收口至 `RegimenCoordinator`。

### Changed & Fixed (P0 临床安全加固与体验闭环)
- 加固 [`RedFlagDetector`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/Context/RedFlagDetector.swift)：新增局部分句否定前缀过滤（防止「没有黑便」「不发烧」误触发熔断），并扩充神经/卒中急症、严重过敏/喉头水肿与孕期高危急症三类红线词表。
- 强化 [`DietaryAdaptationHelper`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/Context/DietaryAdaptationHelper.swift)：全面落地孕哺期去薏米/荷叶/艾草、生理期防寒凉/过热泡脚、控糖低 GI 替换、痛风去浓肉汤/海鲜/菌菇、胃反流去空腹姜辣、高血压控盐温和洗足及坚果过敏原替换，并覆盖运动与睡前起居卡片。
- 打通 [`MainTabView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/MainTabView.swift) 与 [`ProfileAndSettingsView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/ProfileAndSettingsView.swift) 的天气联动闭环，在「我的」页点击「按天气重排今日」可直接切回「今日」并触发微调；清理 `TodayTimelineView` 冗余未用弹窗状态。

### Added (四诊合参：细微体感与自定兼症补充)
- 为 [`UserConstitutionProfile`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Models/UserConstitutionProfile.swift) 新增 `customSymptoms: [String]` 持久化字段，支持在首次四诊建档与画像编辑中记录个性化身体细节。
- 升级 [`OnboardingFlowView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Onboarding/OnboardingFlowView.swift) Step 2 四诊辨证：
  - 引入「细微体感与兼症补充（选填）」交互卡片，分设【咽喉口面】（晨起咽喉有痰/口干口苦等）、【手足出汗】（脚容易出汗/手心烦热出汗/手脚冰凉湿冷等）、【胸腹消化】、【睡眠精力】4 大高频生活化微症状分类胶囊，一键快速勾选。
  - 提供自定义输入框与快捷添加，支持打字录入任意细微体感，已选兼症支持随时点击删除。
  - 在 Step 4 初诊医嘱总结中直观展示「已结合考量的兼症细节」，并在四诊合参诊断描述中重点回扣。
- 升级 [`AIService`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIService.swift)、[`AIPromptBuilder`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/AI/AIPromptBuilder.swift) 与 [`LocalContextPlanner`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Services/LocalContextPlanner.swift)：
  - 当检测到兼症补充（如「早上有痰」、「脚容易出汗」）时，自动在第 2 层排疑生成极具针对性的辨证追问（如痰的白稀泡沫/黄稠、汗出的冷热手足温凉）。
  - 在第 1 天的顺时行动卡片中点对点针对性回扣（早间顺时饮温化晨起痰湿、晚间温水泡脚彻底擦干足趾防受凉收敛足汗），并在 `reasoning` 中交代因果。
- 升级 [`ProfileSheetView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Modals/ProfileSheetView.swift) 与 [`ProfileAndSettingsView`](file:///Users/yiyi/Projects/LaoZhongYi/AuraLife/Views/Home/ProfileAndSettingsView.swift)：在长期画像面板中可随时查看、添加与移除关注的兼症，并作为日常调摄的重要依据。

### Added (Phase 9 优先级 2：14 天 HealthKit 生理基线交叉验证)
- 扩展 `HealthKitSyncService`：在同步今日步数/睡眠/体重之外，拉取近 14 天静息心率、HRV SDNN、睡眠均值与规律度、深睡、睡眠腕温偏差与经期趋势，并生成中医寒热虚实交叉验证提示（佐证，非确诊）。
- 为 `DailyContextSnapshot` 新增 14 天基线持久化字段（`healthAvgRestingHR` / `healthAvgHRVSDNN` / `healthAvgSleepHours14d` / `healthSleepRegularityScore` / `healthWristTempDeviationC` / `healthMenstrualTrendNote` / `healthBaselineSummary`），同步注入 `AISnapshotContext` 与 Prompt。
- 升级 `OnboardingFlowView` Step 1/3：支持读取并展示 14 天生理基线卡片；建档辨证与初诊方案生成纳入基线交叉验证。
- 升级 `ContextEnvironmentSheet` 展示 14 天基线指标网格与交叉验证摘要；今日/我的页同步 HealthKit 时一并写入基线。

### Changed (Phase 9 优先级 2)
- 升级 `AIPromptBuilder` / `AIService` / `LocalContextPlanner`：建档追问、四诊合参与日常微调均参考 14 天基线；离线引擎可据心率/腕温/睡眠基线微调兼夹标签与温燥尺度，并小幅提升置信度。
- 更新 `NSHealthShareUsageDescription` 说明涵盖 14 天生理趋势读取目的。

### Added (Phase 9 优先级 3 + 望面色：自然光面色采集)
- 升级 `TongueCaptureSheet` 支持 `DiagnosticCaptureMode`（`.tongue` 舌象 / `.face` 素颜自然光面色），为建档与日常自检提供素颜面色光泽、浮肿与潮红辅助拍摄与照度质检。

### Changed (Phase 9 优先级 3 + 望面色)
- 升级 `OnboardingFlowView` Step 2，新增可选「自然光素颜面色（+8% 置信度）」模块。
- 升级 `AIService` 支持多张多模态图片同时传入（舌象 + 面色），同步更新 `AIPromptBuilder` 与 `LocalContextPlanner` 将面色纳入追问与初诊辨证。
- 在 `ProfileAndSettingsView` 新增「自然光素颜面色自检」入口。

### Added (三栏架构与防焦虑体验重构)
- 新增 `MainTabView` 原生三栏主框架（`今日` / `调养` / `我的`），将今日执行与整体调养进度解耦；更新 `ContentView` 在完成建档后进入 `MainTabView`。
- 新增 `RegimenProgressView`（「调养」Tab 主视图）：集中展示当前分期进度条、治法总则、转段标准与复诊入口、本阶段饮食红绿灯清单、临床四阶段路线图、体质偏颇分值走势及「调理医案 / 微调流水」档案。
- 新增 `ProfileAndSettingsView`（「我的」Tab 主视图）：统一收口体征画像编辑与报告导入、城市气象与 HealthKit 同步、温和提醒设置、自然光舌象拍摄质检、AI 引擎配置与诊断日志，以及重新建档入口。
- 在 `AIStructuredModels`、`AIStructuredSchemas`、`RegimenPhase` 与 `ActionCard` 中新增初诊医嘱总结字段（`plainDiagnosis`、`strategyOverview`、`expectedTimeline`）、饮食红绿灯边界 `AIDietaryBoundaryPayload`，以及卡片 `corePrinciple`（核心原则）与 `flexibleSwapHint`（弹性替代/加餐提示）。

### Changed (三栏架构与防焦虑体验重构)
- 重构 `OnboardingFlowView` Step 4 为专页「初诊医嘱总结页」：先用大白话交代当前主要问题、整体分步调理思路、大概周期与起效观察点及饮食红绿灯边界，再点击「明白思路，看今日具体安排」进入首页。
- 极致精简首页 `RecoveryBannerView` 顶栏（移除原右上角 4 枚图标按钮），提升 `TodayTimelineView` 阅读呼吸感；点击分期或治则横条可直接跳转至「调养」Tab。
- 升级 `SwipeableActionCard` 为饮食卡片增加「参考示范」标记，展开后展示「核心原则」与「弹性/加餐提示」；升级 `QuickCheckInBar` 与 `LocalContextPlanner` 新增「中午聚餐吃多了 / 没按计划吃」和「晚上还饿想加餐」零负罪感共情纠偏支持。

### Added (临床安全与生活化加固)
- 新增 `RedFlagDetector` 与 `RedFlagWarningSheet`（支持 `#Preview`），并在 `AIStructuredModels`、`AIStructuredSchemas`、`AIPromptBuilder`、`TodayTimelineView` 与 `PhaseFollowUpSheet` 中接入 `redFlagWarning` 医疗红线熔断机制：命中黑便/便血、胸痛喘憋、剧烈腹痛/高热等高危信号时阻止推荐食疗或运动并建议线下就医（支持食物/铁剂染色误触二次确认）。
- 新增 `DietaryAdaptationHelper`，统一在离线规划、复诊转段、建档与「换一换」中执行忌口食材替换（忌海鲜/素食/忌乳制品/忌牛羊肉/忌蛋/忌姜）及「外卖/食堂」真实可执行点餐方案改写（禁用需开火炖煮 40 分钟药膳汤）。

### Changed (临床安全与生活化加固)
- 升级早间第一张饮食卡片为「温热早餐 + 顺时饮（08:00-09:00）」，同步更新 `AIPromptBuilder`、`MockDataSeeder`、`AIService` 与 `LocalContextPlanner`，避免脾虚气虚用户空腹喝茶伤胃。
- 升级 `SolarTermCalculator`（新增 `climateCalibratedGuidance`）、`DailyContextSnapshot`、`AIPromptBuilder`、`AIService` 与 `LocalContextPlanner`，明确南北方实时体感温湿度优先于传统节气规律（湿暖气候避免盲目推荐纯姜温燥）。

### Added (Phase 9 优先级 1：首次建档引导、4+2 问诊与标准化舌象)
- 新增 `OnboardingFlowView` 四步首次使用建档流程（支持 `#Preview`）：基础体征与饮食/运动偏好（含「示例体验」入口）→ 四诊合参辨体质 → 环境定位与通知授权 → 初诊结果与首日方案生成。
- 新增 `TongueCaptureSheet`（`AVFoundation` 自然白光自动白平衡拍摄引导 + `CoreImage` 照度质检 + 模拟器相册兜底），并在 `project.pbxproj` 补充 `NSCameraUsageDescription` 权限说明。
- 在 `AIStructuredModels`、`AIStructuredSchemas`、`AIPromptBuilder`、`AIService` 与 `LocalContextPlanner` 中新增「4+2 自适应十问歌追问」（`auralife_onboarding_followup`）及「四诊合参初诊定方」（`auralife_onboarding_assessment`），支持上热下寒、寒湿、湿热等精细辨证与「置信度 + 3 天以方测证试探校准」。

### Changed (Phase 9 优先级 1)
- 补全每日顺时生活卡片节奏，从 4 张升级为 5 张（早间食养、午间正餐、下午导引/运动、傍晚轻食晚餐、睡前起居），同步更新 `AIPromptBuilder`、`AIStructuredSchemas`、`MockDataSeeder`、`AIService` 与 `LocalContextPlanner`。
- 优化 `OnboardingFlowView` 自适应问诊交互：第 1 题（寒热大方向）保持明确单选并消除 `/` 歧义，第 2～4 题（二便、口腔饮水、精力体感）拆分为独立症状胶囊多选（含「均无/正常」自动互斥），并在 `LocalContextPlanner` 中支持兼夹症状识别（如轻度气郁、肠胃敏感、轻微气虚）。
- 新增 `FlowLayout` 自动换行流式标签布局，在 `OnboardingFlowView` 与 `ProfileSheetView` 中支持自然换行展示；同时在建档 Step 1 扩充常用饮食/运动预设并支持自由添加自定义忌口、运动限制及特殊说明。
- 为 `UserConstitutionProfile` 新增 `constitutionConfidencePercent`、`assessmentMethod` 与 `needsCalibrationTrial` 字段；在 `TodayTimelineView` 复诊转段时自动根据反馈校准置信度。
- 升级 `ContentView` 自动区分新用户建档与存量用户平滑进入；在 `ProfileSheetView` 展示置信度与「重新运行首次四诊合参建档引导」入口。
- 更新 `.cursor/rules/auralife.mdc`，补充 Phase 9（含优先级 1～3）完整规划。

### Added (Phase 8：体质画像动态演化与个人医案档案)
- 新增 `ConstitutionEvolutionRecord` SwiftData 模型，按周期沉淀证型评估、治法总则、主体质分值趋势、演化总结与耐受反馈；在 `UserConstitutionProfile` 中新增 `toleranceNotes` 持久化字段并在 `MockDataSeeder` 注入初始建档基线。
- 在 `AIStructuredModels`、`AIStructuredSchemas` 与 `LocalContextPlanner` 中为复诊转段新增 `evolutionSpec`（`AIConstitutionEvolutionPayload`），支持好转转段时自动温和更新体质标签与评分。

### Changed (Phase 8)
- 升级 `AIPromptBuilder` 将 `toleranceNotes`（既往食材/运动耐受反馈）纳入长期体质画像 Prompt，使后续规划越用越贴合个体反应。
- 升级 `PhaseFollowUpSheet` 展示体质演化与耐受沉淀预览；在 `TodayTimelineView` 确认转段时自动写回 `UserConstitutionProfile` 并创建 `ConstitutionEvolutionRecord`。
- 升级 `ProfileSheetView` 新增「体质演化轨迹 & 耐受记忆」柱状趋势与反馈标签；将 `AdjustmentHistorySheet` 升级为「调理医案档案」（支持「调理医案」与「微调流水」双标签切换）。

### Added (Phase 7：周期复诊转段闭环)
- 新增 `FollowUpOutcome`（明显好转 / 略有改善需巩固 / 仍有不适或新变化）与 `RegimenPhase.shouldSuggestFollowUp` 复诊节点判定逻辑。
- 新增 `PhaseFollowUpBannerCard`（今日时间轴复诊提示卡）与 `PhaseFollowUpSheet`（复诊评估与转段预览弹窗，支持 `#Preview`）。
- 在 `AIStructuredModels`、`AIStructuredSchemas`、`AIPromptBuilder` 与 `AIService` 中新增 `evaluatePhaseFollowUp` 接口与 `auralife_phase_transition` Schema，在 `LocalContextPlanner` 中完善四阶段逐级推演逻辑（`急症治标 → 祛邪疏通 → 缓调扶正 → 顺时固本`）。

### Changed (Phase 7)
- 升级 `RegimenPhaseRoadmapSheet`，支持在阶段路线图中随时手动发起「阶段复诊 / 评估转段」。
- 升级 `TodayTimelineView`，支持自动归档旧阶段、开启或顺延阶段、重排当日卡片、记录 `ChatAdjustmentLog` 并同步刷新温和通知。

### Added (Phase 6：两段式轻问诊与寒热虚实辨证追问)
- 新增 `SymptomTriageSheet` 轻问诊弹窗（支持 `#Preview`），针对存在寒热虚实歧义的症状输入提供 1～2 道极简点选胶囊题与可选体感补充。
- 在 `AIStructuredModels` 与 `AIStructuredSchemas` 中新增 `resolutionStatus`（`needsClarification` / `readyToAdjust`）、`clarificationReason` 与 `triageQuestions` 双分支结构化输出。
- 在 `LocalContextPlanner` 中实现「同症异治」离线演示辨证逻辑：寒湿偏盛推荐温中焦米姜水，湿热积滞自动撤姜改用冬瓜荷叶淡饮与清疏导滞。

### Changed (Phase 6)
- 升级 `AIPromptBuilder`、`AIService` 与 `TodayTimelineView`，实现偏好调整直出 Diff、模糊症状先追问再定方的两段式动态微调流，并将辨证结论记入 `ChatAdjustmentLog` 与 `AdjustmentDiffSheet`。
- 在 `QuickCheckInBar` 快捷状态词中新增「昨晚吃坏肚子了」，便于直接触发两段式轻问诊体验。

### Added (Phase 5：中医分期与治法模型)
- 新增 `RegimenPhase` SwiftData 模型与 `RegimenStageKind` 四期临床枚举（`急症治标期` / `祛邪疏通期` / `缓调扶正期` / `顺时固本期`），记录治法总则、预计周期、转段标准（Exit Criteria）、下一阶段方向与生命周期状态。
- 新增 `RegimenPhaseRoadmapSheet` 视图，展示当前调理阶段进度条、治法总则、转段标准、中医四阶段演进路线图与历史阶段记录。
- 为 `DailyContextSnapshot` 关联 `regimenPhase` 与 `therapeuticPrinciple`（支持 SwiftData 轻量级迁移），并在 `MockDataSeeder` 中为存量数据自动补全初始阶段关联。

### Changed (Phase 5)
- 升级 `AIStructuredModels` 与 `AIStructuredSchemas`，在多日规划（`AIMultiDayPlanResponse`）与动态微调（`AIAdjustmentResponse`）中强制输出 `phaseSpec`（分期、治法总则、预计天数、转段标准）。
- 升级 `AIPromptBuilder`、`AIService` 与 `LocalContextPlanner`，将当前中医分期与治法总则注入全部 LLM Prompt 与离线演示引擎。
- 升级首页 `RecoveryBannerView` 与 `AdjustmentDiffSheet`，展示当前分期进度（如 `第 1/3 天`）及「治则」横条，应用微调时自动归档旧阶段并切换至新阶段。

---

## [0.1.0] - 2026-11-16 (main)

### Added (Phase 1：MVP 骨架与本地数据)
- 创建 `AuraLife.xcodeproj`（iOS 17.0+ / Swift 6.0 / SwiftData），建立 `UserConstitutionProfile`、`DailyContextSnapshot`、`ActionCard`、`ChatAdjustmentLog` 四大核心模型。
- 建立治愈系东方极简自适应主题 `AuraTheme`（温润米白/墨黑底色 + 鼠尾草绿/暖姜黄/黛青灰）与 `HapticFeedback` 触觉反馈。
- 实现首页 `TodayTimelineView` 与 `SwipeableActionCard`（左滑完成、右滑换一换、点击展开详情），内置 `MockDataSeeder` 与 `PreviewSupport`。
- 实现 `ProfileSheetView` 与 `ConstitutionReportParser`，支持粘贴第三方体质报告文本或通过 `Vision` OCR 识别截图自动提取体质标签。

### Added (Phase 2：LLM 动态引擎与诊断工具)
- 封装 `AIService`、`AIConfiguration`、`KeychainHelper` 与 `AIPromptBuilder`，支持 OpenAI / 兼容接口、Anthropic Claude 与 Google Gemini。
- 基于 `AIStructuredSchemas` 强制执行 Structured Outputs（JSON Schema）与原生 `URLSession` SSE 流式输出，内置三层决策漏斗与离线演示引擎兜底。
- 支持未来 3 日顺时规划生成（`生成3日计划`）、跨日微调确认 `AdjustmentDiffSheet` 与单卡异步局部「换一换」。
- 新增 `AISettingsSheet`（支持 Keychain 存储密钥、HTTP 代理配置与一键连通性测试）及 `AILogSheet` / `AILogger`（Console + App 内实时请求诊断日志）。

### Added (Phase 3：生态感知与多模态)
- 接入 `WeatherContextService`（`CoreLocation` + `WeatherKit` + Open-Meteo 实时气象兜底）与 `SolarTermCalculator`（二十四节气顺时提示）。
- 接入 `HealthKitSyncService` 读取今日步数、昨晚睡眠时长与最新体重，并将环境/体征上下文全面注入 AI Prompt。
- 新增 `PhotoCheckInIntent`（自动识别 / 舌象苔色 / 餐食打卡 / 体检报告）与 `ContextEnvironmentSheet`（含 4 套城市气候模拟预设）。

### Added (Phase 4：温和通知与体验打磨)
- 新增 `GentleNotificationService` 与 `TimeSlotParser`，支持按中文时段标签与提前量调度本地提醒，提供通知内「标记已完成」与「15分钟后再提醒」快捷操作。
- 新增 `NotificationSettingsSheet` 提醒配置与测试页；升级 `SwipeableActionCard` 增加「当下顺时」焦点高亮与全天完成收尾提示卡片。
- 保存 `.cursor/rules/auralife.mdc` 规范与 Phase 5–8 演进路线图。
