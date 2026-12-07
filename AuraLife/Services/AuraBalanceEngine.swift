import Foundation
import SwiftData
import SwiftUI

enum MicroBalanceKind: String, Sendable {
    case acupressure = "捏一捏"
    case drink = "喝一口"
    case takeaway = "点对单"
    case microMove = "动一下"

    var systemImage: String {
        switch self {
        case .acupressure: return "hand.tap.fill"
        case .drink: return "cup.and.saucer.fill"
        case .takeaway: return "bag.fill"
        case .microMove: return "figure.walk"
        }
    }

    var accentColor: Color {
        switch self {
        case .acupressure: return AuraTheme.inkSlate
        case .drink: return AuraTheme.sageGreen
        case .takeaway: return AuraTheme.warmGinger
        case .microMove: return AuraTheme.sageGreen
        }
    }
}

struct MicroBalanceAction: Identifiable, Sendable, Equatable {
    let id: String
    let kind: MicroBalanceKind
    let timeHint: String
    let title: String
    let detail: String
    let whyNote: String
    let takeawayKeywords: [String]
    let takeawayOrderNote: String?
    let rebalanceEvent: AuraBalanceEvent
}

struct BalanceGuideResult: Identifiable, Sendable {
    let id = UUID()
    let userInput: String
    let verdictBadge: String
    let empathyHeadline: String
    let orderTips: [String]
    let counterBalanceTip: String
    let swapAlternativeTitle: String
    let swapAlternativeDetail: String
    let dinnerGentleTitle: String
    let dinnerGentleDetail: String
    let vibeEvent: AuraBalanceEvent
    let source: AIServiceSource
}

enum AuraBalanceEngine {
    // MARK: - 气韵三层实时推演（底色层 + 客观环境与步数节律层 + 24h消耗/找回事件层）

    @MainActor
    static func computeVibeSnapshot(
        profile: UserConstitutionProfile?,
        snapshot: DailyContextSnapshot,
        allSnapshots: [DailyContextSnapshot] = [],
        motion: MotionActivityContextSnapshot = .unavailable,
        now: Date = .now
    ) -> AuraVibeSnapshot {
        // 连续三轴起点：温润中和(0.0)、较清透(0.70)、平稳偏满(0.72)
        var thermal = 0.0
        var clarity = 0.70
        var vitality = 0.72
        var factors: [AuraCausalFactor] = []

        // ── Layer 1：个人底色（慢变量）──
        let tagsText = (profile?.constitutionTags ?? []).joined(separator: " ")
        let safetyFlags = profile?.healthSafetyFlags ?? []

        if tagsText.contains("阳虚") || tagsText.contains("寒") {
            thermal -= 0.26
            vitality -= 0.08
            factors.append(AuraCausalFactor(
                id: "base_cold",
                dimension: .thermal,
                icon: "snowflake",
                title: "偏寒体质底色",
                impactNote: "气韵天然偏冷，更需温煦",
                magnitude: 0.24
            ))
        }
        if tagsText.contains("湿热") || tagsText.contains("阴虚") || tagsText.contains("内热") {
            thermal += 0.26
            factors.append(AuraCausalFactor(
                id: "base_warm",
                dimension: .thermal,
                icon: "flame",
                title: "偏热体质底色",
                impactNote: "底温略高，容易生燥",
                magnitude: 0.24
            ))
        }
        if tagsText.contains("痰湿") || tagsText.contains("湿") {
            clarity -= 0.15
            factors.append(AuraCausalFactor(
                id: "base_damp",
                dimension: .clarity,
                icon: "drop.halffull",
                title: "易积湿体质底色",
                impactNote: "通畅度更容易受潮湿和甜腻影响",
                magnitude: 0.18
            ))
        }
        if tagsText.contains("气虚") {
            vitality -= 0.14
            factors.append(AuraCausalFactor(
                id: "base_qi",
                dimension: .vitality,
                icon: "wind",
                title: "气虚底色",
                impactNote: "能量余量宜留有余裕",
                magnitude: 0.18
            ))
        }
        if safetyFlags.contains(where: { $0.contains("生理期") }) {
            vitality -= 0.15
            thermal -= 0.08
            factors.append(AuraCausalFactor(
                id: "base_menstrual",
                dimension: .vitality,
                icon: "moon.stars",
                title: "生理期护养阶段",
                impactNote: "自然转入温和蓄能",
                magnitude: 0.30
            ))
        }

        if let stage = snapshot.regimenPhase?.stageKind {
            switch stage {
            case .acuteRelief:
                clarity -= 0.16
                vitality -= 0.22
                factors.append(AuraCausalFactor(
                    id: "stage_acute",
                    dimension: .vitality,
                    icon: "heart.text.square",
                    title: "处于急性缓和期",
                    impactNote: "优先轻柔蓄能，不宜折腾",
                    magnitude: 0.34
                ))
            case .dampnessClearing:
                clarity -= 0.08
                vitality -= 0.04
            case .tonifying:
                vitality += 0.04
            case .maintenance:
                clarity += 0.06
                vitality += 0.08
            }
        }

        // ── Layer 2：客观感知层（气象 + 气压/露点/温差 + 昼夜周内节律 + iPhone CoreMotion）──
        let effectiveTemp = snapshot.weatherApparentTempC != 0 ? snapshot.weatherApparentTempC : snapshot.weatherTempC
        let tempShift = min(1.0, max(-1.0, (effectiveTemp - 21.0) / 14.0)) * 0.44
        thermal += tempShift

        let windChill = (effectiveTemp <= 16.0 && snapshot.weatherWindSpeedKmh >= 18.0) ? -0.14 : 0.0
        thermal += windChill

        if tempShift + windChill <= -0.16 {
            let chillNote = windChill < 0 ? "寒风加重偏凉感" : "环境温度偏凉"
            factors.append(AuraCausalFactor(
                id: "weather_cold",
                dimension: .thermal,
                icon: "thermometer.snowflake",
                title: "\(snapshot.city)体感 \(Int(effectiveTemp.rounded()))°C",
                impactNote: chillNote,
                magnitude: abs(tempShift + windChill) + 0.12
            ))
        } else if tempShift >= 0.16 {
            factors.append(AuraCausalFactor(
                id: "weather_warm",
                dimension: .thermal,
                icon: "sun.max",
                title: "\(snapshot.city)体感 \(Int(effectiveTemp.rounded()))°C",
                impactNote: "外界温热，气韵偏暖散",
                magnitude: abs(tempShift) + 0.12
            ))
        }

        if snapshot.weatherTempDelta24hC <= -4.5 {
            thermal -= 0.18
            vitality -= 0.06
            factors.append(AuraCausalFactor(
                id: "weather_drop",
                dimension: .thermal,
                icon: "arrow.down.right",
                title: "24 小时骤降 \(Int(abs(snapshot.weatherTempDelta24hC).rounded()))°C",
                impactNote: "忽冷易耗阳气，球色微收",
                magnitude: 0.36
            ))
        }

        let isLowPressure = snapshot.weatherPressureHpa > 800 && snapshot.weatherPressureHpa <= 1007.0
        let isHighHumidity = snapshot.weatherHumidity >= 76.0 || snapshot.weatherDewPointC >= 20.0 || snapshot.weatherCondition.contains("雨")

        if isLowPressure {
            clarity -= 0.16
            vitality -= 0.05
        }
        if isHighHumidity {
            clarity -= 0.18
        } else if snapshot.weatherHumidity <= 46.0 && !snapshot.weatherCondition.contains("雨") {
            clarity += 0.10
        }

        if isLowPressure && isHighHumidity {
            factors.append(AuraCausalFactor(
                id: "weather_pressure_humid",
                dimension: .clarity,
                icon: "cloud.rain",
                title: "气压偏低 (\(Int(snapshot.weatherPressureHpa.rounded())) hPa) · 湿度 \(Int(snapshot.weatherHumidity.rounded()))%",
                impactNote: "低气压叠加潮闷，墨雾加重下沉",
                magnitude: 0.42
            ))
        } else if isLowPressure {
            factors.append(AuraCausalFactor(
                id: "weather_pressure",
                dimension: .clarity,
                icon: "gauge.with.dots.needle.33percent",
                title: "海平面气压偏低 (\(Int(snapshot.weatherPressureHpa.rounded())) hPa)",
                impactNote: "气压沉闷，身体易感发重",
                magnitude: 0.32
            ))
        } else if isHighHumidity {
            factors.append(AuraCausalFactor(
                id: "weather_humid",
                dimension: .clarity,
                icon: "humidity",
                title: "\(snapshot.weatherCondition) · 湿度 \(Int(snapshot.weatherHumidity.rounded()))%",
                impactNote: "空气湿重，通畅度略降",
                magnitude: 0.30
            ))
        } else if snapshot.weatherHumidity <= 48.0 && snapshot.weatherCondition.contains("晴") {
            factors.append(AuraCausalFactor(
                id: "weather_clear",
                dimension: .clarity,
                icon: "sun.horizon",
                title: "天朗气清 · 湿度 \(Int(snapshot.weatherHumidity.rounded()))%",
                impactNote: "外界干爽，助气韵清透",
                magnitude: 0.16
            ))
        }

        // iPhone CoreMotion 本机被动活动推演
        if motion.isSedentaryDaytime(at: now) {
            clarity -= 0.16
            vitality -= 0.04
            factors.append(AuraCausalFactor(
                id: "motion_sedentary",
                dimension: .clarity,
                icon: "chair.lounge",
                title: "近 2.5 小时仅走 \(motion.recentSteps2_5h) 步",
                impactNote: "白天久坐不动，气机容易发沉",
                magnitude: 0.35
            ))
        } else if motion.hasRecentWalkBoost {
            clarity += 0.12
            vitality += 0.05
            factors.append(AuraCausalFactor(
                id: "motion_walk",
                dimension: .clarity,
                icon: "figure.walk",
                title: "近 2.5 小时步行 \(motion.recentSteps2_5h) 步",
                impactNote: "适度走动让气韵更清透轻盈",
                magnitude: 0.25
            ))
        }

        if motion.hasHighDailyLoad {
            vitality -= 0.18
            factors.append(AuraCausalFactor(
                id: "motion_load",
                dimension: .vitality,
                icon: "shoeprints.fill",
                title: "今日已走 \(motion.todaySteps) 步",
                impactNote: "体力消耗偏大，转入舒缓蓄能",
                magnitude: 0.34
            ))
        }

        // 昼夜与周内节律
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        let weekday = calendar.component(.weekday, from: now) // 1=Sun, 2=Mon...6=Fri, 7=Sat

        switch hour {
        case 22...23, 0...5:
            vitality -= 0.24
            factors.append(AuraCausalFactor(
                id: "circadian_night",
                dimension: .vitality,
                icon: "moon.stars.fill",
                title: "夜深收束时段",
                impactNote: "光球自然收拢，进入蓄能休养",
                magnitude: 0.33
            ))
        case 13...15:
            clarity -= 0.07
            vitality -= 0.07
            factors.append(AuraCausalFactor(
                id: "circadian_afternoon",
                dimension: .vitality,
                icon: "sun.haze",
                title: "午后生理小低谷",
                impactNote: "轻微犯困发沉属正常节律",
                magnitude: 0.15
            ))
        case 6...8:
            vitality -= 0.05
        default:
            break
        }

        if (2...6).contains(weekday) && hour >= 17 && hour < 22 {
            vitality -= 0.06
        }

        // ── Layer 3：近 24 小时消耗 / 找回事件层（线性衰减）──
        let sourceSnapshots = allSnapshots.isEmpty ? [snapshot] : allSnapshots
        var seenIDs = Set<UUID>()
        let activeEvents = sourceSnapshots
            .flatMap(\.recentVibeEvents)
            .filter { event in
                guard event.decayWeight(at: now) > 0.02 else { return false }
                return seenIDs.insert(event.id).inserted
            }
            .sorted { $0.timestamp < $1.timestamp }

        for event in activeEvents {
            let weight = event.decayWeight(at: now)
            thermal += event.thermalDelta * weight * 1.4
            clarity -= event.dampnessDelta * weight
            vitality += event.energyDelta * weight
        }

        if let latestEvent = activeEvents.last {
            let weight = latestEvent.decayWeight(at: now)
            let isRestore = latestEvent.isRestoring
            factors.append(AuraCausalFactor(
                id: "event_\(latestEvent.id.uuidString)",
                dimension: abs(latestEvent.dampnessDelta) >= abs(latestEvent.energyDelta) ? .clarity : .vitality,
                icon: isRestore ? "leaf.fill" : "cup.and.saucer.fill",
                title: isRestore ? "刚找回：\(latestEvent.label)" : "消化中：\(latestEvent.label)",
                impactNote: isRestore ? "气韵正在温和回稳" : "余波会在 24 小时内自然散去",
                magnitude: 0.45 * max(0.45, weight)
            ))
        }

        thermal = min(1.0, max(-1.0, thermal))
        clarity = min(1.0, max(0.0, clarity))
        vitality = min(1.0, max(0.0, vitality))

        let latestEvent = activeEvents.last
        let hasRecentConsumeRipple = activeEvents.contains { !$0.isRestoring && ($0.dampnessDelta > 0.08 || $0.energyDelta < -0.10) }
        let hasRecentRestoreRipple = latestEvent?.isRestoring ?? false

        // 排序选出最具解释力的 Top 3 归因
        let topFactors = Array(
            factors
                .sorted { $0.magnitude > $1.magnitude }
                .prefix(3)
        )

        // 生成唯一一句极简神态语与综合基调
        let tone: AuraMoodTone
        let headline: String
        let poeticStatusLine: String
        let allowance: IndulgenceAllowance

        if snapshot.regimenPhase?.stageKind == .acuteRelief || vitality <= 0.44 {
            tone = .recharging
            headline = "正在蓄能 · 宜温缓"
            if hour >= 22 || hour < 6 {
                poeticStatusLine = "夜深转入蓄能，宜静心安歇"
            } else if motion.hasHighDailyLoad {
                poeticStatusLine = "今日步履充盈，正在温柔蓄能"
            } else {
                poeticStatusLine = "气力正在蓄能，宜温缓歇息"
            }
            allowance = .gentleCare
        } else if clarity <= 0.44 && thermal >= 0.22 {
            tone = .warmAmber
            headline = "偏暖微滞 · 宜清顺"
            poeticStatusLine = hasRecentConsumeRipple
                ? "刚有些微燥波动，宜清顺调和"
                : "外界偏闷底温略高，气韵微沉"
            allowance = .moderate
        } else if clarity <= 0.44 {
            tone = .coolHeavy
            headline = "气韵偏沉 · 宜疏通"
            if motion.isSedentaryDaytime(at: now) && (isLowPressure || isHighHumidity) {
                poeticStatusLine = "气压偏低又久坐，气韵略沉"
            } else if isLowPressure || isHighHumidity {
                poeticStatusLine = "空气湿闷，气韵似起一层薄雾"
            } else if motion.isSedentaryDaytime(at: now) {
                poeticStatusLine = "久坐略滞，起身透口气就轻快"
            } else {
                poeticStatusLine = "此刻略沉，起身动一动就顺了"
            }
            allowance = .moderate
        } else if thermal <= -0.32 {
            tone = .coolHeavy
            headline = "偏寒微敛 · 今日宜暖"
            poeticStatusLine = snapshot.weatherTempDelta24hC <= -4.5
                ? "气温骤降偏凉，热茶护住暖意"
                : "天色偏凉，宜喝口温热护暖"
            allowance = .moderate
        } else if thermal >= 0.34 {
            tone = .warmAmber
            headline = "微暖偏燥 · 宜润清"
            poeticStatusLine = "气韵微暖偏散，宜清润舒缓"
            allowance = .moderate
        } else if hour >= 21 || hour < 6 {
            tone = .sereneClear
            headline = "气韵安和 · 宜收神"
            poeticStatusLine = "气韵安稳清和，夜里安心入静"
            allowance = .greenLight
        } else {
            tone = .sereneClear
            headline = "气韵清透 · 饱满自在"
            poeticStatusLine = vitality >= 0.72
                ? "气韵清透饱满，今天很有底气"
                : "气韵温润清透，状态稳稳的"
            allowance = .greenLight
        }

        let solar = snapshot.resolvedSolarTerm
        let ambientHint = "\(snapshot.city) \(Int(snapshot.weatherTempC.rounded()))°C \(snapshot.weatherCondition) · \(solar.name)"

        let eventLabel: String? = latestEvent.map { event in
            event.isRestoring ? "已找回一点：\(event.label)" : "消化中：\(event.label)"
        }

        return AuraVibeSnapshot(
            tone: tone,
            poeticStatusLine: poeticStatusLine,
            headline: headline,
            allowance: allowance,
            thermal: thermal,
            clarity: clarity,
            vitality: vitality,
            causalFactors: topFactors,
            ambientHint: ambientHint,
            activeEventLabel: eventLabel,
            hasRecentConsumeRipple: hasRecentConsumeRipple,
            hasRecentRestoreRipple: hasRecentRestoreRipple
        )
    }

    // MARK: - 此刻配平小事生成器（捏穴位 / 喝茶水 / 外卖点单 / 身体微动作，绝不教做菜）

    @MainActor
    static func pickMicroBalanceAction(
        for vibe: AuraVibeSnapshot,
        profile: UserConstitutionProfile?,
        snapshot: DailyContextSnapshot,
        excludingID: String? = nil,
        now: Date = .now
    ) -> MicroBalanceAction {
        let pool = buildMicroBalancePool(for: vibe, profile: profile, snapshot: snapshot, now: now)
        if let excludingID,
           let currentIndex = pool.firstIndex(where: { $0.id == excludingID }) {
            return pool[(currentIndex + 1) % pool.count]
        }
        return pool.first!
    }

    @MainActor
    private static func buildMicroBalancePool(
        for vibe: AuraVibeSnapshot,
        profile: UserConstitutionProfile?,
        snapshot: DailyContextSnapshot,
        now: Date
    ) -> [MicroBalanceAction] {
        let hour = Calendar.current.component(.hour, from: now)
        let diningEnv = profile?.diningEnvironment ?? "外卖"
        let dietPrefs = profile?.dietaryPreferences ?? []
        let safetyFlags = profile?.healthSafetyFlags ?? []
        let constraints = DietaryConstraints(preferences: dietPrefs, healthSafetyFlags: safetyFlags)

        // 1. 外卖点单小笺（临近午饭 11-13 点、晚饭 17-19 点自动置顶）
        let dummyCard = ActionCard(
            category: .diet,
            timeSlot: hour >= 17 ? "傍晚 18:00-19:00" : "中午 12:00-13:30",
            title: "点对一顿舒服的外卖",
            actionDetail: "",
            reasoning: ""
        )
        let takeaway = DietaryAdaptationHelper.takeawaySuggestions(
            for: dummyCard,
            diningEnvironment: diningEnv == "居家做饭" ? "外卖" : diningEnv,
            dietaryPreferences: dietPrefs,
            healthSafetyFlags: safetyFlags
        )

        let takeawayAction = MicroBalanceAction(
            id: "takeaway_meal_\(hour >= 17 ? "evening" : "lunch")",
            kind: .takeaway,
            timeHint: hour >= 17 ? "傍晚点单参考" : "午间点单参考",
            title: vibe.tone == .warmAmber ? "这顿选清淡少油口，吃完不犯困" : "点一份热乎好消化的外卖",
            detail: "不用自己开火做菜，直接在外卖软件搜下面这几样，记得把备注勾上。",
            whyNote: "结合你今天的\(vibe.headline)与\(snapshot.city)气候，选温热少油蛋白最不容易下午发困。",
            takeawayKeywords: takeaway.keywords,
            takeawayOrderNote: takeaway.orderNote,
            rebalanceEvent: AuraBalanceEvent(label: "吃了清顺一餐", thermalDelta: 0.0, dampnessDelta: -0.10, energyDelta: 0.12)
        )

        // 2. 捏一捏（穴位按揉，1 分钟零成本）
        let acupressureAction: MicroBalanceAction
        if vibe.tone == .recharging {
            acupressureAction = MicroBalanceAction(
                id: "acupressure_head",
                kind: .acupressure,
                timeHint: "工位 1 分钟",
                title: "按揉太阳穴 + 搓热耳廓 1 分钟",
                detail: "双手食指轻轻打圈按太阳穴 30 秒，再把两只耳朵搓热，比硬灌冰美式提神舒服得多。",
                whyNote: "气力蓄能阶段疏通头部气血，缓解眼酸和脑子发蒙。",
                takeawayKeywords: [],
                takeawayOrderNote: nil,
                rebalanceEvent: AuraBalanceEvent(label: "按揉提神", thermalDelta: 0.02, dampnessDelta: -0.05, energyDelta: 0.14)
            )
        } else {
            acupressureAction = MicroBalanceAction(
                id: "acupressure_neiguan",
                kind: .acupressure,
                timeHint: "工位 1 分钟",
                title: "按揉内关穴，解掉胃里发闷发腻",
                detail: "手腕横纹往下三指正中（两根筋之间），左右手各用大拇指轻按 30 秒至微微酸胀。",
                whyNote: "刚喝过奶茶、久坐或吃得偏重时，按内关能最快把中焦闷胀感顺下去。",
                takeawayKeywords: [],
                takeawayOrderNote: nil,
                rebalanceEvent: AuraBalanceEvent(label: "按揉内关穴", thermalDelta: -0.04, dampnessDelta: -0.12, energyDelta: 0.06)
            )
        }

        // 3. 喝一口（茶饮/热饮，办公室直接接水/冲泡）
        let drinkTitle: String
        let drinkDetail: String
        if constraints.isPregnantOrNursing || constraints.hasReflux {
            drinkTitle = "接一杯温热白开水或淡淡陈皮水"
            drinkDetail = "先小口喝半杯温水润一润，避开冰饮、浓茶和刺激姜辣。"
        } else if vibe.tone == .warmAmber {
            drinkTitle = "泡杯热大麦茶或陈皮水，压压腻味"
            drinkDetail = "工位接热水焖 3 分钟小口温饮，下午别再点加奶盖的冰饮。"
        } else if vibe.tone == .recharging && hour < 12 {
            drinkTitle = "先喝半杯热豆浆/热燕麦，别空腹冰咖啡"
            drinkDetail = "路过便利店顺手带一份热饮+鸡蛋垫垫胃，上午专注力会稳很多。"
        } else {
            drinkTitle = "接杯温热水，顺手离开冰饮一小时"
            drinkDetail = "起身去茶水间接一杯 45°C 左右的温水，顺便活动下肩颈。"
        }

        let drinkAction = MicroBalanceAction(
            id: "drink_gentle",
            kind: .drink,
            timeHint: "随时 · 30 秒",
            title: drinkTitle,
            detail: drinkDetail,
            whyNote: "温度和时机比复杂配方更重要，先护住胃气，身体自己会慢慢调匀。",
            takeawayKeywords: [],
            takeawayOrderNote: nil,
            rebalanceEvent: AuraBalanceEvent(label: "喝了温润饮品", thermalDelta: vibe.tone == .warmAmber ? -0.06 : 0.05, dampnessDelta: -0.10, energyDelta: 0.08)
        )

        // 4. 动一下（极简微动作 / 睡前放松）
        let moveAction: MicroBalanceAction
        if hour >= 20 {
            let safeFoot = constraints.isPregnantOrNursing || constraints.isMenstrual || constraints.hasHypertension
            moveAction = MicroBalanceAction(
                id: "move_evening",
                kind: .microMove,
                timeHint: "睡前 · 10 分钟",
                title: safeFoot ? "温水轻洗双足 + 睡前深呼吸" : "40°C 温水泡脚 10 分钟",
                detail: safeFoot
                    ? "用 ≤38°C 温水轻洗双脚 8 分钟擦干（不过烫出汗），躺下后缓慢腹式呼吸 5 次。"
                    : "泡到脚背微暖微润就擦干，之后少看手机少喝水，明天醒来人会轻快很多。",
                whyNote: "把白天浮在上面的疲惫往下引，今晚睡深一点就是最好的回血。",
                takeawayKeywords: [],
                takeawayOrderNote: nil,
                rebalanceEvent: AuraBalanceEvent(label: "睡前舒缓泡脚", thermalDelta: 0.04, dampnessDelta: -0.12, energyDelta: 0.16)
            )
        } else {
            moveAction = MicroBalanceAction(
                id: "move_office",
                kind: .microMove,
                timeHint: "工位 · 2 分钟",
                title: "靠椅背伸个大懒腰 + 深呼气 5 次",
                detail: "双手十指交叉向上推直，配合深长呼气 5 次把胸口和肩膀拉展开，顺便远眺窗外。",
                whyNote: "久坐最容易让气滞发沉，两分钟拉伸比硬撑着看屏幕有用得多。",
                takeawayKeywords: [],
                takeawayOrderNote: nil,
                rebalanceEvent: AuraBalanceEvent(label: "拉伸透口气", thermalDelta: 0.0, dampnessDelta: -0.08, energyDelta: 0.10)
            )
        }

        // 按时段与当下状态智能排序：饭点优先外卖点单，久坐发沉优先拉伸疏通，刚消耗优先穴位/热茶
        let isMealWindow = (11...13).contains(hour) || (17...19).contains(hour)
        if isMealWindow {
            return [takeawayAction, drinkAction, acupressureAction, moveAction]
        } else if hour >= 20 {
            return [moveAction, acupressureAction, drinkAction, takeawayAction]
        } else if vibe.hasRecentConsumeRipple || vibe.tone == .warmAmber {
            return [acupressureAction, drinkAction, moveAction, takeawayAction]
        } else if vibe.clarity <= 0.48 {
            return [moveAction, drinkAction, acupressureAction, takeawayAction]
        } else {
            return [drinkAction, acupressureAction, moveAction, takeawayAction]
        }
    }

    // MARK: - 意图分流：日常配平/享乐/外卖/疲惫 vs 急症临床微调

    static func isBalanceGuideEligible(_ input: String) -> Bool {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let clinicalOverrideKeywords = [
            "拉肚子", "腹泻", "拉稀", "吃坏", "肚子疼", "腹痛", "发烧", "高热",
            "呕吐", "大便", "黑便", "便血", "螃蟹", "过敏", "胸痛", "胸闷",
            "不想游泳", "室内", "天气", "降温", "下雨"
        ]
        if clinicalOverrideKeywords.contains(where: { trimmed.contains($0) }) {
            return false
        }

        // 默认所有日常状态倾诉、想吃想喝、外卖点单与疲惫感受均优先进入极简「配平小笺」
        return true
    }

    // MARK: - 结构化结果转换 & 离线智能配平

    static func makeResult(
        from response: AIBalanceGuideResponse,
        userInput: String,
        source: AIServiceSource
    ) -> BalanceGuideResult {
        BalanceGuideResult(
            userInput: userInput,
            verdictBadge: response.verdictBadge,
            empathyHeadline: response.empathyHeadline,
            orderTips: response.orderTips,
            counterBalanceTip: response.counterBalanceTip,
            swapAlternativeTitle: response.swapAlternativeTitle,
            swapAlternativeDetail: response.swapAlternativeDetail,
            dinnerGentleTitle: response.dinnerGentleTitle,
            dinnerGentleDetail: response.dinnerGentleDetail,
            vibeEvent: AuraBalanceEvent(
                label: response.rippleLabel.isEmpty ? String(userInput.prefix(8)) : response.rippleLabel,
                thermalDelta: max(-0.5, min(0.5, response.thermalDelta)),
                dampnessDelta: max(-0.5, min(0.5, response.dampnessDelta)),
                energyDelta: max(-0.5, min(0.5, response.energyDelta))
            ),
            source: source
        )
    }

    static func offlineBalanceGuideResponse(
        input: String,
        vibeHeadline: String,
        allowanceLabel: String,
        profile: AIProfileContext?,
        snapshot: AISnapshotContext
    ) -> AIBalanceGuideResponse {
        let constraints = DietaryConstraints(
            preferences: profile?.dietaryPreferences ?? [],
            healthSafetyFlags: profile?.healthSafetyFlags ?? []
        )
        let isGreen = allowanceLabel.contains("自在")
        let isPostEvent = input.contains("刚") || input.contains("已经") || input.contains("昨晚") || input.contains("喝了") || input.contains("吃了") || input.contains("吃撑")

        // 场景 1：奶茶 / 果茶 / 甜品 / 零食 / 咖啡
        if input.contains("奶茶") || input.contains("果茶") || input.contains("甜") || input.contains("零食") || input.contains("咖啡") || input.contains("拿铁") || input.contains("美式") || input.contains("冰") {
            if isPostEvent {
                return AIBalanceGuideResponse(
                    verdictBadge: "喝完拉回 · 零负担",
                    empathyHeadline: "已经喝了就开心享受，现在顺手做两件小事把甜腻和凉气散掉就行。",
                    orderTips: [
                        "现在接半杯温热白水或大麦茶慢慢喝，冲淡嘴里和胃里的甜腻感",
                        "顺手按揉手腕内侧「内关穴」各 30 秒，防下午犯困胀肚",
                        "今天剩余时间不再碰冰饮与高糖小零食"
                    ],
                    counterBalanceTip: "晚上那顿自动帮你改清爽些（少主食多热汤青菜），明早起来照样轻快。",
                    swapAlternativeTitle: "热陈皮大麦茶",
                    swapAlternativeDetail: "先泡一杯温热陈皮大麦茶解腻，晚上吃清淡热汤。",
                    dinnerGentleTitle: "清汤鸡丝蔬菜碗（少主食）",
                    dinnerGentleDetail: "喝过甜饮/冷饮后，晚饭选清淡高蛋白热食，睡前不发沉。",
                    thermalDelta: input.contains("冰") ? -0.10 : 0.08,
                    dampnessDelta: 0.24,
                    energyDelta: 0.02,
                    rippleLabel: "刚喝完饮品"
                )
            }

            var tips: [String] = []
            if constraints.needsLowGI {
                tips.append("甜度选「无糖 / 零卡糖」，优先真茶拿铁或纯茶底鲜奶")
            } else {
                tips.append("甜度选「三分糖或微糖」，茶底优先乌龙、红茶或大麦茶（比厚乳轻很多）")
            }
            if constraints.isMenstrual || constraints.hasReflux {
                tips.append("温度选「热饮或温热」，不要加冰和浓芝士奶盖，护住肠胃")
            } else {
                tips.append("温度选「去冰或常温」，小料选茶冻/寒天，避开芝士奶盖与黑糖波霸")
            }
            if constraints.avoidDairy {
                tips.append("奶底换成「燕麦奶或厚椰乳/纯茶」，避开牛奶乳制品")
            } else {
                tips.append("点中杯刚刚好解馋，喝前先吃两口温食垫一垫别空腹灌")
            }

            let counterTip = constraints.isPregnantOrNursing
                ? "喝完晚饭清淡少主食，睡前多喝温水或散步 10 分钟，第二天照样轻快。"
                : "喝完回工位泡一口热陈皮水或大麦茶解腻，晚饭少吃两口主食就能平掉。"

            return AIBalanceGuideResponse(
                verdictBadge: isGreen ? "状态在线 · 放心喝" : "微调可喝 · 少遭罪",
                empathyHeadline: isGreen
                    ? "这几天状态挺稳的，下午想喝杯奶茶开心一下完全没问题，不用有负担。"
                    : "最近身体略微有点负荷，这样点既能过嘴瘾，也不会喝完发腻犯困。",
                orderTips: tips,
                counterBalanceTip: counterTip,
                swapAlternativeTitle: "热陈皮红茶拿铁（三分糖）或无糖热乌龙",
                swapAlternativeDetail: "外带选温热无奶盖纯茶拿铁，茶香解乏又不糊胃。",
                dinnerGentleTitle: "清汤鸡丝蔬菜碗（少主食）",
                dinnerGentleDetail: "下午喝了奶茶，晚饭自动帮你调成高蛋白清汤蔬菜，睡前不发沉。",
                thermalDelta: 0.08,
                dampnessDelta: 0.24,
                energyDelta: 0.05,
                rippleLabel: "喝了杯奶茶"
            )
        }

        // 场景 1.5：聚餐喝酒 / 小酌应酬（优先于通用“聚餐”匹配）
        if input.contains("喝酒") || input.contains("饮酒") || input.contains("小酌") || input.contains("应酬") {
            return AIBalanceGuideResponse(
                verdictBadge: "聚餐护胃 · 少宿醉",
                empathyHeadline: "场合需要小酌几杯没关系，提前垫好胃、穿插喝温水，明天起来头不沉。",
                orderTips: [
                    "第一口酒前先吃点温热主食、豆腐或喝口热汤垫胃，千万别空腹喝",
                    "每喝两杯酒穿插喝半杯温白水或常温淡茶，帮身体稀释并加速代谢",
                    "避开冰镇啤酒配太油辣的烤串，同桌优先夹清炒青菜与菌菇"
                ],
                counterBalanceTip: "回到家喝一杯温蜂蜜水或温热白水再睡；明早吃碗清淡热粥，气韵很快稳回来。",
                swapAlternativeTitle: "温热大麦茶或少度微醺慢饮",
                swapAlternativeDetail: "同样能融入氛围，但护住肠胃且不影响夜里深睡。",
                dinnerGentleTitle: "次日清淡温热小米粥 + 水煮蛋",
                dinnerGentleDetail: "酒后次日以温软清淡护胃为主，把湿热和燥意慢慢散出去。",
                thermalDelta: 0.24,
                dampnessDelta: 0.26,
                energyDelta: -0.10,
                rippleLabel: "聚餐小酌"
            )
        }

        // 场景 2：火锅 / 烧烤 / 麻辣烫 / 炸鸡 / 聚餐 / 吃撑
        if input.contains("火锅") || input.contains("烧烤") || input.contains("麻辣") || input.contains("炸鸡") || input.contains("烤肉") || input.contains("聚餐") || input.contains("吃多了") || input.contains("吃撑") || input.contains("夜宵") || input.contains("宵夜") {
            if isPostEvent {
                return AIBalanceGuideResponse(
                    verdictBadge: "大餐兜底 · 顺一下",
                    empathyHeadline: "吃开心最重要！接下来只需要做两件最轻的事，明天就不容易水肿爆痘。",
                    orderTips: [
                        "现在喝一杯温热大麦茶或淡陈皮水，别喝冰水把油脂凝住",
                        "饭后站立或慢慢散步 15 分钟，顺时针轻轻揉肚子 30 圈",
                        "明天早上先吃一顿清淡热粥或热豆浆，把这顿油脂顺出去"
                    ],
                    counterBalanceTip: "不用节食硬扛，下一顿正常吃清淡温热的就全拉回来了。",
                    swapAlternativeTitle: "清顺萝卜陈皮热汤",
                    swapAlternativeDetail: "下顿直接来一碗清甜白萝卜汤配少许瘦肉/豆腐。",
                    dinnerGentleTitle: "冬瓜萝卜陈皮清顺汤（少主食）",
                    dinnerGentleDetail: "大餐之后下一顿自动切清淡热汤，轻松把多余油腻顺出去。",
                    thermalDelta: 0.26,
                    dampnessDelta: 0.30,
                    energyDelta: -0.04,
                    rippleLabel: "吃了顿大餐"
                )
            }

            var tips: [String] = []
            if constraints.hasGout {
                tips.append("锅底选清汤/菌菇番茄，千万别喝老汤，少碰动物内脏和海鲜")
            } else {
                tips.append("先点鸳鸯清汤锅或微辣，先把菌菇、冬瓜、绿叶菜下在清汤锅垫底")
            }
            if constraints.hasHypertension {
                tips.append("蘸料少放沙茶酱和腐乳，用蒜泥+香油+少量生抽+醋调碟，少摄入隐形盐")
            } else {
                tips.append("蘸料改用「醋+蒜泥+小米辣+少量香油」，比麻酱油碟清爽一半")
            }
            tips.append("配饮选「常温大麦茶或热茶」，避开冰啤酒和冰镇甜饮料")

            let swapTitle = constraints.hasGout
                ? "去皮白切鸡 + 蒜蓉时蔬温食套餐"
                : "潮汕牛肉清汤锅（配大量绿叶菜）"
            return AIBalanceGuideResponse(
                verdictBadge: isGreen ? "开心聚餐 · 放心吃" : "聪明点菜 · 不水肿",
                empathyHeadline: "忙碌之余吃顿热辣痛快的很解压，按下面 3 步吃，明天不容易水肿上火。",
                orderTips: tips,
                counterBalanceTip: "吃完回家喝杯温陈皮水，明天早上先吃一顿清淡热粥/豆浆就全拉回来了。",
                swapAlternativeTitle: swapTitle,
                swapAlternativeDetail: "同样吃得热乎满足，但汤清少油，吃完不口渴不难受。",
                dinnerGentleTitle: "清顺热萝卜/冬瓜汤 + 少许蛋白（清肠减负）",
                dinnerGentleDetail: "大餐之后下一顿自动替你换清淡热汤，轻松把多出来的油腻顺出去。",
                thermalDelta: 0.28,
                dampnessDelta: 0.30,
                energyDelta: 0.02,
                rippleLabel: "吃了顿火锅烤肉"
            )
        }

        // 场景 2.6：受凉 / 吹空调 / 轻微不适
        if input.contains("受凉") || input.contains("着凉") || input.contains("吹空调") || input.contains("不舒服") || input.contains("发冷") {
            let drinkTip = constraints.hasReflux || constraints.isPregnantOrNursing
                ? "先慢慢喝一杯温热白水或淡红枣水，避开浓姜辣刺激肠胃"
                : "现在泡一杯温热红糖姜水或热红茶慢慢喝，喝到后背微微出一点暖意最好"
            return AIBalanceGuideResponse(
                verdictBadge: "先护住暖意 · 暂缓消耗",
                empathyHeadline: "刚觉出有点发凉或不对劲时最容易拉回来，今天别硬扛，先把自己捂暖。",
                orderTips: [
                    drinkTip,
                    "护住后颈、小腹和脚踝别再直吹风，今天彻底避开冷饮和冰水果",
                    "如果伴随发烧、剧烈腹痛或持续加重，请及时线下就医别只靠食养"
                ],
                counterBalanceTip: "今晚别做剧烈出大汗的运动，温水泡泡脚、比平时早半小时睡下最管用。",
                swapAlternativeTitle: "一碗热乎葱白蛋花汤或清炖热面",
                swapAlternativeDetail: "趁热吃一碗简单热汤面，暖胃发散最稳妥。",
                dinnerGentleTitle: "清淡热汤面 / 温热山药瘦肉粥",
                dinnerGentleDetail: "受凉时肠胃运化变慢，吃温软好消化的热食最舒服。",
                thermalDelta: -0.22,
                dampnessDelta: 0.10,
                energyDelta: -0.14,
                rippleLabel: "有点受凉不适"
            )
        }

        // 场景 2.7：聊聊近期调养 / 长期节奏
        if input.contains("调养") || input.contains("调一调") || input.contains("长期") {
            let tempC = Int(snapshot.weatherTempC.rounded())
            return AIBalanceGuideResponse(
                verdictBadge: "顺时调养 · 慢慢来",
                empathyHeadline: "调养不用一下子改变全部生活，顺着这阵子 \(snapshot.city) \(tempC)°C 的天时，先稳住三件小事就够了。",
                orderTips: [
                    "每天第一口先喝半杯温水，把早上的肠胃温柔叫醒",
                    "想放纵吃重口或喝奶茶时不用忍，记下来让我帮你把下一顿顺清爽就行",
                    "想看得更细时，可以切去底部「调养」看阶段节奏，或用左下角相机拍自然光舌象"
                ],
                counterBalanceTip: "连续顺应三五天，你会明显感觉午后没那么沉、早起更有底气。",
                swapAlternativeTitle: "现在先倒一杯温水慢慢喝完",
                swapAlternativeDetail: "最小的一步，马上就能开始。",
                dinnerGentleTitle: "",
                dinnerGentleDetail: "",
                thermalDelta: 0.0,
                dampnessDelta: -0.06,
                energyDelta: 0.08,
                rippleLabel: "开启顺时调养"
            )
        }

        // 场景 3：没睡好 / 熬夜 / 困 / 累
        if input.contains("没睡好") || input.contains("熬夜") || input.contains("困") || input.contains("累") || input.contains("没精神") {
            var tips: [String] = [
                constraints.needsLowGI
                    ? "早上先喝杯热无糖豆浆 + 1个水煮蛋，稳住血糖上午才不会猛犯困"
                    : "早上吃碗温热小米粥配鸡蛋，别空腹猛灌冰美式刺激胃",
                "如果一定要喝咖啡，选「热拿铁 / 热美式」，垫完早饭再喝",
                "午饭避开太油腻的猪脚饭和重辣盖浇饭，吃完容易直接“饭气攻心”困一整个下午"
            ]
            if constraints.hasReflux {
                tips[1] = "胃容易反酸时今天先用热温水或淡淡大麦茶提神，暂缓黑咖啡"
            }
            return AIBalanceGuideResponse(
                verdictBadge: "先回回血 · 温和提神",
                empathyHeadline: "没睡好硬灌冰咖啡只会越喝越虚，今天先把胃垫暖，上午效率反而稳。",
                orderTips: tips,
                counterBalanceTip: "中午能眯 15 分钟就闭眼养神；今晚早半小时泡个温水脚睡下，明天就满电了。",
                swapAlternativeTitle: "热豆浆/热燕麦配鸡蛋 + 午间清汤粉面",
                swapAlternativeDetail: "最省事的便利店/外卖组合，既暖胃又不会造成午后血糖骤降犯困。",
                dinnerGentleTitle: "山药豆腐温汤 + 软嫩蛋白（早休护神）",
                dinnerGentleDetail: "没睡好的夜晚别吃太撑，温软八分饱最助今夜深睡回血。",
                thermalDelta: -0.05,
                dampnessDelta: 0.12,
                energyDelta: -0.32,
                rippleLabel: "昨晚没睡好"
            )
        }

        // 场景 4：外卖点单 / 发沉 / 通用状态倾诉
        let tempC = Int(snapshot.weatherTempC.rounded())
        let isCool = snapshot.weatherTempC <= 16
        return AIBalanceGuideResponse(
            verdictBadge: "\(snapshot.city) \(tempC)°C · 点单参考",
            empathyHeadline: isCool
                ? "今天外头偏凉，点一份热乎带汤的外卖，吃完浑身暖洋洋也不犯困。"
                : "给你挑了 3 个外卖平台随手能搜到、吃完最舒服的搭配：",
            orderTips: [
                constraints.vegetarian
                    ? "搜「菌菇豆腐煲」「素食热汤面」或「轻食温热豆腐碗」"
                    : (constraints.hasGout ? "搜「去皮白切鸡饭」「清蒸鸡胸轻食碗」或「番茄鸡蛋面」" : "搜「潮汕牛肉粉(清汤)」「去皮白切鸡饭」或「清汤米线」"),
                "外卖备注直接填：少油少盐、不要冰饮、\(constraints.hasReflux ? "免辣免葱蒜" : "微辣或免辣")",
                "油大重口的菜先拿旁边热汤稍微涮一下再吃，七八分饱就停"
            ],
            counterBalanceTip: "饭后站立或慢走 10 分钟再坐回工位，下午肚子不胀、脑子也清醒。",
            swapAlternativeTitle: constraints.vegetarian ? "杂粮素菜热汤面（半面多菜）" : "清汤鸡丝粉（多青菜少油）",
            swapAlternativeDetail: "出餐快、不踩雷，全城外卖 15 分钟都能搜到。",
            dinnerGentleTitle: "",
            dinnerGentleDetail: "",
            thermalDelta: input.contains("沉") ? -0.06 : 0.0,
            dampnessDelta: input.contains("沉") ? 0.24 : -0.10,
            energyDelta: input.contains("沉") ? -0.10 : 0.12,
            rippleLabel: input.contains("沉") ? "有点发沉" : "清顺点外卖"
        )
    }

    // MARK: - 落库执行

    @MainActor
    static func applyBalanceChoice(
        guide: BalanceGuideResult,
        chooseAlternative: Bool,
        snapshot: DailyContextSnapshot,
        profile: UserConstitutionProfile?,
        in context: ModelContext
    ) {
        if chooseAlternative {
            let positiveEvent = AuraBalanceEvent(
                label: "选了轻爽替代",
                thermalDelta: min(0.0, guide.vibeEvent.thermalDelta),
                dampnessDelta: -0.14,
                energyDelta: 0.08
            )
            snapshot.appendVibeEvent(positiveEvent)

            let sorted = snapshot.sortedCards
            if let currentDietCard = sorted.first(where: { !$0.isCompleted && $0.category == .diet })
                ?? sorted.first(where: { $0.category == .diet }) {
                currentDietCard.title = guide.swapAlternativeTitle
                currentDietCard.actionDetail = guide.swapAlternativeDetail
                currentDietCard.reasoning = "顺应你的选择切换为低负担解馋方案。"
                currentDietCard.isCompleted = false
            }

            let log = ChatAdjustmentLog(
                userInput: "配平选择：\(guide.userInput) → 换轻爽替代",
                aiSummary: "已切换为「\(guide.swapAlternativeTitle)」",
                affectedCardTitles: [guide.swapAlternativeTitle],
                wasApplied: true
            )
            context.insert(log)
        } else {
            snapshot.appendVibeEvent(guide.vibeEvent)

            var affected: [String] = []
            if !guide.dinnerGentleTitle.isEmpty {
                let sorted = snapshot.sortedCards
                if let eveningCard = sorted.last(where: { !$0.isCompleted && $0.category == .diet })
                    ?? sorted.first(where: { !$0.isCompleted && $0.category == .diet }) {
                    let adapted = DietaryAdaptationHelper.adaptCard(
                        title: guide.dinnerGentleTitle,
                        detail: guide.dinnerGentleDetail,
                        reasoning: "帮你把之前的放纵/疲惫温柔拉回平衡。",
                        timeSlot: eveningCard.timeSlot,
                        diningEnvironment: profile?.diningEnvironment ?? "居家做饭",
                        dietaryPreferences: profile?.dietaryPreferences ?? [],
                        healthSafetyFlags: profile?.healthSafetyFlags ?? []
                    )
                    eveningCard.title = adapted.title
                    eveningCard.actionDetail = adapted.detail
                    eveningCard.reasoning = adapted.reasoning
                    eveningCard.isCompleted = false
                    affected.append(adapted.title)
                }
            }

            let log = ChatAdjustmentLog(
                userInput: "配平记录：\(guide.userInput)",
                aiSummary: "[\(guide.source.rawValue)] \(guide.verdictBadge)：\(guide.counterBalanceTip)",
                affectedCardTitles: affected,
                wasApplied: true
            )
            context.insert(log)
        }

        try? context.save()
    }
}
