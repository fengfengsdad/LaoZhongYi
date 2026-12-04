import Foundation
import SwiftUI

enum AuraDimension: String, Codable, Sendable {
    case thermal   // 寒 ↔ 热
    case clarity   // 清透 ↔ 发沉
    case vitality  // 蓄能 ↔ 饱满

    var title: String {
        switch self {
        case .thermal: return "寒热"
        case .clarity: return "通畅"
        case .vitality: return "气力"
        }
    }
}

/// 轻点光球时展示的可解释归因因子（人话呈现“此刻为何如此”）。
struct AuraCausalFactor: Identifiable, Codable, Sendable, Equatable {
    let id: String
    let dimension: AuraDimension
    let icon: String
    let title: String
    let impactNote: String
    let magnitude: Double
}

enum AuraMoodTone: String, Codable, Sendable {
    case sereneClear   // 气韵清透 · 自在平衡
    case coolHeavy     // 外寒微沉 · 宜温润
    case warmAmber     // 略燥微滞 · 宜清顺
    case recharging    // 蓄能回稳 · 宜缓养
}

enum IndulgenceAllowance: String, Codable, Sendable {
    case greenLight
    case moderate
    case gentleCare

    var badgeText: String {
        switch self {
        case .greenLight: return "气韵饱满 · 自在享乐"
        case .moderate: return "微调可享 · 顺手找回"
        case .gentleCare: return "蓄能时刻 · 宜温润慢养"
        }
    }

    var badgeColor: Color {
        switch self {
        case .greenLight: return AuraTheme.sageGreen
        case .moderate: return AuraTheme.warmGinger
        case .gentleCare: return AuraTheme.inkSlate
        }
    }
}

/// 24 小时内的消耗/找回微事件（喝奶茶、吃火锅、熬夜、喝温水、散步），会随时间自然衰减回稳。
struct AuraBalanceEvent: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let timestamp: Date
    let label: String
    /// -1.0（偏寒）~ +1.0（偏热）
    let thermalDelta: Double
    /// -1.0（清透疏通）~ +1.0（厚腻发沉）
    let dampnessDelta: Double
    /// -1.0（消耗蓄能）~ +1.0（回血饱满）
    let energyDelta: Double

    init(
        id: UUID = UUID(),
        timestamp: Date = .now,
        label: String,
        thermalDelta: Double,
        dampnessDelta: Double,
        energyDelta: Double
    ) {
        self.id = id
        self.timestamp = timestamp
        self.label = label
        self.thermalDelta = thermalDelta
        self.dampnessDelta = dampnessDelta
        self.energyDelta = energyDelta
    }

    /// 24 小时线性衰减权重，让昨晚的消耗或没睡好在第二天自然淡出回稳。
    func decayWeight(at now: Date = .now) -> Double {
        let elapsedHours = max(0, now.timeIntervalSince(timestamp) / 3600.0)
        guard elapsedHours < 24.0 else { return 0.0 }
        return max(0.0, 1.0 - (elapsedHours / 24.0))
    }

    var isRestoring: Bool {
        energyDelta > 0.05 || dampnessDelta < -0.05
    }
}

/// 首页气韵球（及未来桌面/Watch 小组件）共享的连续三维物理状态快照。
struct AuraVibeSnapshot: Sendable, Equatable {
    let tone: AuraMoodTone
    /// 光球下方唯一一句极简当下神态语（如“低气压加久坐，气韵有点发沉”）
    let poeticStatusLine: String
    /// 供 AI / 卡片内部上下文使用的简洁状态短语
    let headline: String
    let allowance: IndulgenceAllowance

    /// 寒 ↔ 热：-1.0（霜青偏寒）... 0.0（温润中和）... +1.0（暖姜偏热）
    let thermal: Double
    /// 清透 ↔ 发沉：0.0（闷重发沉）... 1.0（清透轻盈）
    let clarity: Double
    /// 蓄能 ↔ 饱满：0.0（低耗蓄能）... 1.0（充盈饱满）
    let vitality: Double

    /// 轻点光球后展示的 Top 2~3 条白话归因
    let causalFactors: [AuraCausalFactor]
    let ambientHint: String
    let activeEventLabel: String?
    let hasRecentConsumeRipple: Bool
    let hasRecentRestoreRipple: Bool

    var thermalStateWord: String {
        if thermal <= -0.28 { return "偏寒" }
        if thermal >= 0.28 { return "偏热" }
        return "温润"
    }

    var clarityStateWord: String {
        if clarity >= 0.66 { return "清透" }
        if clarity <= 0.42 { return "发沉" }
        return "微滞"
    }

    var vitalityStateWord: String {
        if vitality >= 0.68 { return "饱满" }
        if vitality <= 0.44 { return "蓄能" }
        return "平稳"
    }
}

enum QuickMoodPreset: String, CaseIterable, Identifiable, Sendable {
    case feelingGood = "状态饱满"
    case poorSleep = "没睡好"
    case heavyBody = "有点发沉"
    case ateHeavy = "刚吃重口"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .feelingGood: return "sparkles"
        case .poorSleep: return "moon.zzz"
        case .heavyBody: return "cloud"
        case .ateHeavy: return "fork.knife"
        }
    }

    var event: AuraBalanceEvent {
        switch self {
        case .feelingGood:
            return AuraBalanceEvent(label: "状态轻快饱满", thermalDelta: 0.0, dampnessDelta: -0.22, energyDelta: 0.26)
        case .poorSleep:
            return AuraBalanceEvent(label: "昨晚没睡好", thermalDelta: -0.05, dampnessDelta: 0.12, energyDelta: -0.34)
        case .heavyBody:
            return AuraBalanceEvent(label: "身体有点发沉", thermalDelta: -0.06, dampnessDelta: 0.28, energyDelta: -0.14)
        case .ateHeavy:
            return AuraBalanceEvent(label: "刚吃了顿重口", thermalDelta: 0.22, dampnessDelta: 0.28, energyDelta: -0.06)
        }
    }
}
