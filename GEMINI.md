# AuraLife (老中医) 项目规范与工程守则

本项目为 **AuraLife**，一款 iOS 原生、遵循中医辨证思维与现代生活方式结合的「动态上下文感知」顺时生活规划 App。本规范适用于所有在当前仓库中进行的代码编写、重构与 AI 交互。

---

## 1. 核心定位与设计哲学

* **动态上下文感知 (Dynamic Context-Aware)**：抛弃传统死板的固定食谱与机械卡路里计算，结合用户的长期体质画像（中医九种体质/体检报告/14天生理基线）、短期突发反馈（熬夜、受寒、大便黏滞、饮食过量）以及本地实时环境（气温、湿度、节气、空气质量），动态生成并实时微调生活指令。
* **极简时间轴与防焦虑 (Zero-Clutter Today Timeline)**：
  * 首页不作繁琐图表堆砌，聚焦“今日此刻该吃什么、练什么、注意什么”的时间轴卡片流（5 张核心卡片：温热早餐+顺时饮、午间正餐、下午导引/运动、傍晚轻食晚餐、睡前起居）。
  * 强调“食谱只是示范、聚餐吃多不指责、提供弹性加餐/替换”，严禁制造健康焦虑。
* **东方极简温润设计风格 (Apple HIG)**：
  * 采用现代东方极简治愈风色调（米白底色 `canvasBackground`、鼠尾草绿 `sageGreen`、暖姜黄 `warmGinger`、青黛水墨 `inkSlate`、柔和微表面 `subtleSurface`）。
  * 交互注重轻量与触觉反馈（`UIImpactFeedbackGenerator`），提供胶囊状打卡条（`QuickCheckInBar`）与局部卡片“换一换”。

---

## 2. 技术栈与架构约束

* **UI 框架**：SwiftUI（最低支持 iOS 17.0+，遵循 Swift 6 严格并发与现代语法，全量适配深色模式）。
* **本地持久化**：SwiftData。
  * `UserConstitutionProfile`（长期体质标签、身高体重目标、忌口与运动偏好、就餐场景、兼症关注 `customSymptoms`）。
  * `RegimenPhase`（临床分期：急症治标期、祛邪疏通期、缓调扶正期、顺时固本期；治法总则、转段标准、饮食红绿灯边界）。
  * `DailyContextSnapshot`（每日气象、HealthKit 14天基线指标、突发主诉、卡片流水）。
  * `ConstitutionEvolutionRecord`（体质演化轨迹、阶段结案评分、耐受性记忆）。
* **网络与 AI 交互**：
  * 原生 `URLSession` + `Async/Await`，支持 OpenAI / Claude / Gemini 兼容接口与 SSE 流式转写。
  * **强制使用 Structured Outputs (JSON Schema)**：严禁自由字符串拼接解析，保证返回结果类型安全并具备离线降级方案（`LocalContextPlanner`）。
* **系统框架集成**：
  * `HealthKit`：同步今日步数、睡眠时长、体重，并读取近 14 天静息心率、HRV SDNN、睡眠规律、睡眠腕温偏差，用于中医寒热虚实交叉佐证（佐证而非确诊）。
  * `Speech` + `AVAudioEngine`：支持语音口述问诊转写与声息强弱辅助感知。
  * `PhotosUI` / `Vision`：自然光标准化舌象与面色质检采集。

---

## 3. 中医临床决策三层漏斗 (3-Layer Decision Funnel)

在 AI Prompt 编排与离线规划引擎中，必须严格执行以下分层逻辑：

1. **第 0 层：器质性红线熔断 (Red Flag Triage — 最高优先级)**
   * 命中消化道出血（黑便、便血）、心肺急症（胸痛憋闷、冷汗晕厥）、急腹症或持续高热（>38.5°C）时，必须立即熔断：阻止继续推荐食疗或运动，弹窗劝阻并引导至对应科室急诊/面诊。
2. **第 1 层：安全与急症治标优先 (Safety & Acute First)**
   * 若昨晚睡眠不足（<6.5h）、突发吃坏肚子、受寒腹痛、舌苔厚腻，强制进入 `acuteRelief`（急症治标期，2~3天），覆盖长期减重或进补目标。
3. **第 2 层：环境、忌口与就餐场景硬约束 (Context Adaptation)**
   * 气候权重第一：立冬若南方仍 $\ge 24^\circ\text{C}$ 高湿，以实时体感为准，节气仅供参考。
   * 忌口黑名单绝对执行：忌海鲜、忌奶制品、素食者严禁生成对应食材。
   * 就餐场景落地：用户为“外卖”或“食堂”时，**严禁要求开火炖煮 40 分钟药膳汤**，必须提供可直接打菜/点单的实操方案与免煮冲泡茶包。
4. **第 3 层：立法统领与因果交代 (Explainable Reasoning)**
   * 饮食必须有红绿灯边界（绿灯放心吃、黄灯控量、红灯回避与弹性说明）。
   * 每张卡片的 `reasoning` 不超过 30 字，用大白话讲清“结合了你哪项体质/兼症/天气”，问-诊-方-效形成闭环。

---

## 4. Git 分支开发与 CHANGELOG 维护守则

1. **分支策略**：
   * 日常功能开发、测试与重构统一在 **`develop`** 分支进行。
   * 禁止将未经编译验证的中间态代码直接提交到 `main` 分支。
2. **CHANGELOG 维护**：
   * 遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 规范。
   * 每次完成一个 Phase 或核心功能变更时，必须同步更新根目录 `CHANGELOG.md` 的 `## [Unreleased] - develop` 节点（细分为 `Added` / `Changed` / `Fixed`）。
3. **提交前安全检查**：
   * 保证代码符合 Swift 6 严格并发检查。
   * 提交前执行 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild` 保证编译通过（`BUILD SUCCEEDED`）。
   * 严禁将 API Key、私钥或 `.DS_Store`、`xcuserdata` 等本地临时文件推入版本库。
