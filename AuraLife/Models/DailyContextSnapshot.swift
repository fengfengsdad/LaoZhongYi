import Foundation
import SwiftData

@Model
final class DailyContextSnapshot {
    var id: UUID
    var date: Date
    var weatherTempC: Double
    var weatherCondition: String
    var city: String
    var weatherHumidity: Double = 68.0
    var weatherWindSpeedKmh: Double = 9.0
    var weatherSource: String = "默认"
    var solarTermName: String = ""
    var healthStepCount: Int?
    var healthSleepHours: Double?
    var healthLatestWeightKG: Double?
    /// 近 14 天静息心率均值（bpm）
    var healthAvgRestingHR: Double?
    /// 近 14 天 HRV SDNN 均值（ms）
    var healthAvgHRVSDNN: Double?
    /// 近 14 天夜间睡眠时长均值（小时）
    var healthAvgSleepHours14d: Double?
    /// 睡眠规律度 0～100
    var healthSleepRegularityScore: Double?
    /// 睡眠腕温相对基线偏差（°C）
    var healthWristTempDeviationC: Double?
    /// 经期趋势简述
    var healthMenstrualTrendNote: String = ""
    /// 寒热虚实交叉验证摘要（注入 Prompt）
    var healthBaselineSummary: String = ""
    var userReportedSymptoms: [String]
    var recoveryPhase: String
    var therapeuticPrinciple: String = "健脾化湿、温阳理气，循序渐进减重"
    var regimenPhase: RegimenPhase?

    @Relationship(deleteRule: .cascade, inverse: \ActionCard.snapshot)
    var actionCards: [ActionCard]

    init(
        id: UUID = UUID(),
        date: Date = .now,
        weatherTempC: Double = 24.0,
        weatherCondition: String = "晴",
        city: String = "深圳",
        weatherHumidity: Double = 68.0,
        weatherWindSpeedKmh: Double = 9.0,
        weatherSource: String = "默认",
        solarTermName: String = "",
        healthStepCount: Int? = nil,
        healthSleepHours: Double? = nil,
        healthLatestWeightKG: Double? = nil,
        healthAvgRestingHR: Double? = nil,
        healthAvgHRVSDNN: Double? = nil,
        healthAvgSleepHours14d: Double? = nil,
        healthSleepRegularityScore: Double? = nil,
        healthWristTempDeviationC: Double? = nil,
        healthMenstrualTrendNote: String = "",
        healthBaselineSummary: String = "",
        userReportedSymptoms: [String] = [],
        recoveryPhase: String = "日常稳态调理期",
        therapeuticPrinciple: String = "健脾化湿、温阳理气，循序渐进减重",
        regimenPhase: RegimenPhase? = nil,
        actionCards: [ActionCard] = []
    ) {
        self.id = id
        self.date = date
        self.weatherTempC = weatherTempC
        self.weatherCondition = weatherCondition
        self.city = city
        self.weatherHumidity = weatherHumidity
        self.weatherWindSpeedKmh = weatherWindSpeedKmh
        self.weatherSource = weatherSource
        self.solarTermName = solarTermName.isEmpty ? SolarTermCalculator.term(for: date).name : solarTermName
        self.healthStepCount = healthStepCount
        self.healthSleepHours = healthSleepHours
        self.healthLatestWeightKG = healthLatestWeightKG
        self.healthAvgRestingHR = healthAvgRestingHR
        self.healthAvgHRVSDNN = healthAvgHRVSDNN
        self.healthAvgSleepHours14d = healthAvgSleepHours14d
        self.healthSleepRegularityScore = healthSleepRegularityScore
        self.healthWristTempDeviationC = healthWristTempDeviationC
        self.healthMenstrualTrendNote = healthMenstrualTrendNote
        self.healthBaselineSummary = healthBaselineSummary
        self.userReportedSymptoms = userReportedSymptoms
        self.recoveryPhase = recoveryPhase
        self.therapeuticPrinciple = therapeuticPrinciple
        self.regimenPhase = regimenPhase
        self.actionCards = actionCards
    }

    func applyHealthKitSnapshot(_ health: HealthKitSnapshotData) {
        healthStepCount = health.stepsToday
        healthSleepHours = health.sleepHoursLastNight
        healthLatestWeightKG = health.latestWeightKG
        let baseline = health.baseline
        healthAvgRestingHR = baseline.avgRestingHeartRateBPM
        healthAvgHRVSDNN = baseline.avgHRVSDNNMs
        healthAvgSleepHours14d = baseline.avgSleepHours
        healthSleepRegularityScore = baseline.sleepRegularityScore
        healthWristTempDeviationC = baseline.avgWristTempDeviationC
        healthMenstrualTrendNote = baseline.menstrualTrendNote ?? ""
        healthBaselineSummary = baseline.hasMeaningfulData ? baseline.promptLine : ""
    }

    var resolvedSolarTerm: (name: String, guidance: String) {
        let computed = SolarTermCalculator.climateCalibratedGuidance(
            for: date,
            tempC: weatherTempC,
            humidity: weatherHumidity
        )
        return (solarTermName.isEmpty ? computed.name : solarTermName, computed.guidance)
    }

    var isAcuteRecovery: Bool {
        if let regimenPhase {
            return regimenPhase.stageKind == .acuteRelief || regimenPhase.stageKind == .dampnessClearing
        }
        return recoveryPhase.contains("恢复期") || recoveryPhase.contains("治标") || !userReportedSymptoms.isEmpty
    }

    var sortedCards: [ActionCard] {
        actionCards.sorted { $0.sortOrder < $1.sortOrder }
    }
}
