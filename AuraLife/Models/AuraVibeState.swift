import Foundation
import SwiftUI

enum AuraMoodTone: String, Codable, Sendable {
    case sereneClear   // 气韵清润 · 自在吃
    case coolHeavy     // 外寒微沉 · 宜温缓
    case warmAmber     // 略燥微腻 · 宜清顺
    case lowBattery    // 电量偏低 · 宜暖休

    var primaryGradientColor: Color {
        switch self {
        case .sereneClear:
            return AuraTheme.sageGreen
        case .coolHeavy:
            return AuraTheme.inkSlate
        case .warmAmber:
            return AuraTheme.warmGinger
        case .lowBattery:
            return Color(red: 0.56, green: 0.54, blue: 0.50)
        }
    }

    var secondaryGlowColor: Color {
        switch self {
        case .sereneClear:
            return Color(red: 0.78, green: 0.72, blue: 0.45) // 暖金微光
        case .coolHeavy:
            return AuraTheme.sageGreen.opacity(0.65)
        case .warmAmber:
            return Color(red: 0.88, green: 0.48, blue: 0.34) // 琥珀微赤
        case .lowBattery:
            return AuraTheme.warmGinger.opacity(0.55)
        }
    }

    var breathDuration: Double {
        switch self {
        case .sereneClear: return 5.2
        case .coolHeavy: return 6.4
        case .warmAmber: return 4.0
        case .lowBattery: return 7.0
        }
    }
}

enum IndulgenceAllowance: String, Codable, Sendable {
    case greenLight
    case moderate
    case gentleCare

    var badgeText: String {
        switch self {
        case .greenLight: return "状态在线 · 可自在吃"
        case .moderate: return "微调可享 · 顺一下"
        case .gentleCare: return "先回回血 · 宜温润"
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

/// 24 小时内的微行为喂养事件（想喝奶茶/吃火锅/没睡好/顺手完成），会随时间自然衰减回稳。
struct AuraBalanceEvent: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let timestamp: Date
    let label: String
    /// -1.0（偏寒）~ +1.0（偏热）
    let thermalDelta: Double
    /// -1.0（清爽）~ +1.0（厚腻发沉）
    let dampnessDelta: Double
    /// -1.0（耗电疲惫）~ +1.0（充电恢复）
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

    /// 24 小时线性衰减权重，让昨晚的小放纵/没睡好在第二天自然消退。
    func decayWeight(at now: Date = .now) -> Double {
        let elapsedHours = max(0, now.timeIntervalSince(timestamp) / 3600.0)
        guard elapsedHours < 24.0 else { return 0.0 }
        return max(0.0, 1.0 - (elapsedHours / 24.0))
    }
}

/// 首页气韵主舞台（及未来桌面/Watch 小组件）共享的直观状态快照，全部使用大白话。
struct AuraVibeSnapshot: Sendable {
    let tone: AuraMoodTone
    let headline: String
    let subtitle: String
    let allowance: IndulgenceAllowance
    /// 0.0 偏凉 ~ 0.5 居中 ~ 1.0 偏热
    let thermalAxis: Double
    /// 0.0 干爽 ~ 1.0 发沉
    let dampnessAxis: Double
    /// 0.0 省电 ~ 1.0 满电
    let energyAxis: Double
    let ambientHint: String
    let activeRippleLabel: String?
    let hasRecentRipple: Bool
}

enum QuickMoodPreset: String, CaseIterable, Identifiable, Sendable {
    case feelingGood = "状态在线"
    case poorSleep = "没睡好"
    case heavyBody = "有点发沉"
    case ateHeavy = "刚吃杂了"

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
            return AuraBalanceEvent(label: "状态轻快", thermalDelta: 0.0, dampnessDelta: -0.22, energyDelta: 0.28)
        case .poorSleep:
            return AuraBalanceEvent(label: "昨晚没睡好", thermalDelta: -0.05, dampnessDelta: 0.12, energyDelta: -0.35)
        case .heavyBody:
            return AuraBalanceEvent(label: "身体有点发沉", thermalDelta: -0.08, dampnessDelta: 0.30, energyDelta: -0.15)
        case .ateHeavy:
            return AuraBalanceEvent(label: "吃得偏重偏杂", thermalDelta: 0.22, dampnessDelta: 0.28, energyDelta: -0.06)
        }
    }
}
