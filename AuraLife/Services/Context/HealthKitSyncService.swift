import Foundation
import HealthKit

private let healthKitAsleepValues: Set<Int> = [
    HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
    HKCategoryValueSleepAnalysis.asleepCore.rawValue,
    HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
    HKCategoryValueSleepAnalysis.asleepREM.rawValue
]

/// 近 14 天生理基线，用于寒热虚实交叉验证（非诊断结论）。
struct HealthKitBaselineTrend: Sendable, Equatable {
    let windowDays: Int
    let avgRestingHeartRateBPM: Double?
    let avgHRVSDNNMs: Double?
    let avgSleepHours: Double?
    let sleepHoursStdDev: Double?
    let avgDeepSleepHours: Double?
    /// 0～100，越高表示入睡时长越稳定。
    let sleepRegularityScore: Double?
    let avgWristTempDeviationC: Double?
    let menstrualTrendNote: String?
    let nightsWithSleepData: Int
    let tcmCrossValidationHints: [String]
    let summaryLine: String
    let promptLine: String

    static let empty = HealthKitBaselineTrend(
        windowDays: 14,
        avgRestingHeartRateBPM: nil,
        avgHRVSDNNMs: nil,
        avgSleepHours: nil,
        sleepHoursStdDev: nil,
        avgDeepSleepHours: nil,
        sleepRegularityScore: nil,
        avgWristTempDeviationC: nil,
        menstrualTrendNote: nil,
        nightsWithSleepData: 0,
        tcmCrossValidationHints: [],
        summaryLine: "暂无 14 天生理基线",
        promptLine: "暂无近 14 天 HealthKit 生理基线"
    )

    var hasMeaningfulData: Bool {
        avgRestingHeartRateBPM != nil
            || avgHRVSDNNMs != nil
            || avgSleepHours != nil
            || avgWristTempDeviationC != nil
            || (menstrualTrendNote != nil && !(menstrualTrendNote?.isEmpty ?? true))
    }
}

struct HealthKitSnapshotData: Sendable {
    let stepsToday: Int?
    let sleepHoursLastNight: Double?
    let latestWeightKG: Double?
    let baseline: HealthKitBaselineTrend
    let statusMessage: String

    static func unavailable(_ message: String) -> HealthKitSnapshotData {
        HealthKitSnapshotData(
            stepsToday: nil,
            sleepHoursLastNight: nil,
            latestWeightKG: nil,
            baseline: .empty,
            statusMessage: message
        )
    }
}

@MainActor
final class HealthKitSyncService {
    static let shared = HealthKitSyncService()

    private let healthStore = HKHealthStore()
    private let baselineWindowDays = 14

    private init() {}

    var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func syncTodayMetrics() async -> HealthKitSnapshotData {
        guard isAvailable else {
            AILog.warning("HealthKit", "当前设备不支持 HealthKit")
            return .unavailable("当前设备不支持 HealthKit")
        }

        let stepType = HKQuantityType(.stepCount)
        let weightType = HKQuantityType(.bodyMass)
        let sleepType = HKCategoryType(.sleepAnalysis)
        let restingHRType = HKQuantityType(.restingHeartRate)
        let hrvType = HKQuantityType(.heartRateVariabilitySDNN)

        var readTypes: Set<HKObjectType> = [
            stepType, weightType, sleepType, restingHRType, hrvType
        ]

        if let wristTempType = Self.wristTemperatureType() {
            readTypes.insert(wristTempType)
        }
        if let menstrualType = HKObjectType.categoryType(forIdentifier: .menstrualFlow) {
            readTypes.insert(menstrualType)
        }

        do {
            try await healthStore.requestAuthorization(toShare: [], read: readTypes)
        } catch {
            AILog.warning("HealthKit", "授权请求失败: \(error.localizedDescription)")
            return .unavailable("HealthKit 未授权：\(error.localizedDescription)")
        }

        async let steps = fetchTodaySteps(type: stepType)
        async let sleep = fetchLastNightSleepHours(type: sleepType)
        async let weight = fetchLatestWeightKG(type: weightType)
        async let baseline = fetchFourteenDayBaseline(
            sleepType: sleepType,
            restingHRType: restingHRType,
            hrvType: hrvType
        )

        let (resolvedSteps, resolvedSleep, resolvedWeight, resolvedBaseline) = await (
            steps, sleep, weight, baseline
        )

        var parts: [String] = []
        if let resolvedSteps { parts.append("步数 \(resolvedSteps)") }
        if let resolvedSleep { parts.append(String(format: "睡眠 %.1fh", resolvedSleep)) }
        if let resolvedWeight { parts.append(String(format: "体重 %.1fkg", resolvedWeight)) }
        if resolvedBaseline.hasMeaningfulData {
            parts.append("14天基线已就绪")
        }

        let summary = parts.isEmpty
            ? "已连接 HealthKit（暂无今日步数/睡眠记录）"
            : "已同步 HealthKit：\(parts.joined(separator: " · "))"

        AILog.info("HealthKit", "\(summary) | \(resolvedBaseline.summaryLine)")
        return HealthKitSnapshotData(
            stepsToday: resolvedSteps,
            sleepHoursLastNight: resolvedSleep,
            latestWeightKG: resolvedWeight,
            baseline: resolvedBaseline,
            statusMessage: summary
        )
    }

    // MARK: - Today metrics

    private func fetchTodaySteps(type: HKQuantityType) async -> Int? {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: .now, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, _ in
                let count = statistics?.sumQuantity()?.doubleValue(for: .count())
                continuation.resume(returning: count.map { Int($0.rounded()) })
            }
            healthStore.execute(query)
        }
    }

    private func fetchLastNightSleepHours(type: HKCategoryType) async -> Double? {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: .now)
        let windowStart = calendar.date(byAdding: .hour, value: -12, to: startOfToday) ?? startOfToday
        let windowEnd = calendar.date(byAdding: .hour, value: 12, to: startOfToday) ?? .now
        let predicate = HKQuery.predicateForSamples(withStart: windowStart, end: windowEnd, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                guard let categorySamples = samples as? [HKCategorySample], !categorySamples.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }

                let totalSeconds = categorySamples
                    .filter { healthKitAsleepValues.contains($0.value) }
                    .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }

                guard totalSeconds > 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: totalSeconds / 3600.0)
            }
            healthStore.execute(query)
        }
    }

    private func fetchLatestWeightKG(type: HKQuantityType) async -> Double? {
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: nil,
                limit: 1,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                guard let quantitySample = samples?.first as? HKQuantitySample else {
                    continuation.resume(returning: nil)
                    return
                }
                let kg = quantitySample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                continuation.resume(returning: kg > 0 ? kg : nil)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - 14-day baseline

    private func fetchFourteenDayBaseline(
        sleepType: HKCategoryType,
        restingHRType: HKQuantityType,
        hrvType: HKQuantityType
    ) async -> HealthKitBaselineTrend {
        let calendar = Calendar.current
        let end = Date.now
        let start = calendar.date(byAdding: .day, value: -baselineWindowDays, to: calendar.startOfDay(for: end)) ?? end

        // 顺序拉取，避免 Swift 6 下 NSPredicate 跨并发任务传递触发隔离错误。
        let avgRHR = await fetchAverageQuantity(
            type: restingHRType,
            unit: HKUnit.count().unitDivided(by: .minute()),
            start: start,
            end: end
        )
        let avgHRV = await fetchAverageQuantity(
            type: hrvType,
            unit: .secondUnit(with: .milli),
            start: start,
            end: end
        )
        let sleep = await fetchSleepBaseline(type: sleepType, start: start, end: end)
        let wrist = await fetchAverageWristTemperatureDeviation(start: start, end: end)
        let menstrualNote = await fetchMenstrualTrendNote(start: start, end: end)

        return Self.buildBaseline(
            windowDays: baselineWindowDays,
            avgRestingHeartRateBPM: avgRHR,
            avgHRVSDNNMs: avgHRV,
            avgSleepHours: sleep.avgHours,
            sleepHoursStdDev: sleep.stdDev,
            avgDeepSleepHours: sleep.avgDeepHours,
            sleepRegularityScore: sleep.regularityScore,
            avgWristTempDeviationC: wrist,
            menstrualTrendNote: menstrualNote,
            nightsWithSleepData: sleep.nightCount
        )
    }

    private func fetchAverageQuantity(
        type: HKQuantityType,
        unit: HKUnit,
        start: Date,
        end: Date
    ) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .discreteAverage
            ) { _, statistics, _ in
                let value = statistics?.averageQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: value.flatMap { $0 > 0 ? $0 : nil })
            }
            healthStore.execute(query)
        }
    }

    private func fetchAverageWristTemperatureDeviation(start: Date, end: Date) async -> Double? {
        guard let type = Self.wristTemperatureType() else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .discreteAverage
            ) { _, statistics, _ in
                // Apple Sleeping Wrist Temperature 以相对基线的摄氏度偏差存储。
                let value = statistics?.averageQuantity()?.doubleValue(for: .degreeCelsius())
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    private struct SleepBaselineStats {
        let avgHours: Double?
        let stdDev: Double?
        let avgDeepHours: Double?
        let regularityScore: Double?
        let nightCount: Int
    }

    private func fetchSleepBaseline(type: HKCategoryType, start: Date, end: Date) async -> SleepBaselineStats {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                guard let categorySamples = samples as? [HKCategorySample], !categorySamples.isEmpty else {
                    continuation.resume(returning: SleepBaselineStats(
                        avgHours: nil, stdDev: nil, avgDeepHours: nil, regularityScore: nil, nightCount: 0
                    ))
                    return
                }

                let calendar = Calendar.current
                var nightlyHours: [Date: Double] = [:]
                var nightlyDeep: [Date: Double] = [:]

                for sample in categorySamples {
                    // 将跨午夜睡眠归入「醒来日」的前一日键，便于按夜统计。
                    let anchor = sample.endDate
                    let dayKey = calendar.startOfDay(
                        for: calendar.date(byAdding: .hour, value: -12, to: anchor) ?? anchor
                    )
                    let hours = sample.endDate.timeIntervalSince(sample.startDate) / 3600.0

                    if healthKitAsleepValues.contains(sample.value) {
                        nightlyHours[dayKey, default: 0] += hours
                    }
                    if sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue {
                        nightlyDeep[dayKey, default: 0] += hours
                    }
                }

                let totals = Array(nightlyHours.values.filter { $0 >= 3.0 })
                guard !totals.isEmpty else {
                    continuation.resume(returning: SleepBaselineStats(
                        avgHours: nil, stdDev: nil, avgDeepHours: nil, regularityScore: nil, nightCount: 0
                    ))
                    return
                }

                let avg = totals.reduce(0, +) / Double(totals.count)
                let variance = totals.reduce(0.0) { $0 + pow($1 - avg, 2) } / Double(totals.count)
                let std = sqrt(variance)
                // 标准差 0h → 100 分；≥2.5h → 0 分。
                let regularity = max(0, min(100, (1.0 - (std / 2.5)) * 100.0))

                let deepValues = Array(nightlyDeep.values)
                let avgDeep = deepValues.isEmpty
                    ? nil
                    : deepValues.reduce(0, +) / Double(deepValues.count)

                continuation.resume(returning: SleepBaselineStats(
                    avgHours: avg,
                    stdDev: std,
                    avgDeepHours: avgDeep,
                    regularityScore: regularity,
                    nightCount: totals.count
                ))
            }
            healthStore.execute(query)
        }
    }

    private func fetchMenstrualTrendNote(start: Date, end: Date) async -> String? {
        guard let type = HKObjectType.categoryType(forIdentifier: .menstrualFlow) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, _ in
                guard let categorySamples = samples as? [HKCategorySample], !categorySamples.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }

                var light = 0
                var medium = 0
                var heavy = 0
                var days = Set<Date>()
                let calendar = Calendar.current

                for sample in categorySamples {
                    days.insert(calendar.startOfDay(for: sample.startDate))
                    switch sample.value {
                    case HKCategoryValueMenstrualFlow.light.rawValue:
                        light += 1
                    case HKCategoryValueMenstrualFlow.medium.rawValue:
                        medium += 1
                    case HKCategoryValueMenstrualFlow.heavy.rawValue:
                        heavy += 1
                    default:
                        break
                    }
                }

                guard !days.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }

                let intensity: String
                if heavy >= medium && heavy >= light && heavy > 0 {
                    intensity = "经量偏多"
                } else if light > medium && light > heavy {
                    intensity = "经量偏少"
                } else {
                    intensity = "经量中等"
                }

                let spanHint: String
                if days.count >= 8 {
                    spanHint = "近两周经期跨度偏长/频"
                } else if days.count <= 2 {
                    spanHint = "近两周经期天数偏短"
                } else {
                    spanHint = "近两周有 \(days.count) 天经期记录"
                }

                continuation.resume(returning: "\(spanHint)，\(intensity)")
            }
            healthStore.execute(query)
        }
    }

    // MARK: - TCM cross-validation (辅助佐证，非确诊)

    static func buildBaseline(
        windowDays: Int,
        avgRestingHeartRateBPM: Double?,
        avgHRVSDNNMs: Double?,
        avgSleepHours: Double?,
        sleepHoursStdDev: Double?,
        avgDeepSleepHours: Double?,
        sleepRegularityScore: Double?,
        avgWristTempDeviationC: Double?,
        menstrualTrendNote: String?,
        nightsWithSleepData: Int
    ) -> HealthKitBaselineTrend {
        var hints: [String] = []

        if let rhr = avgRestingHeartRateBPM, let hrv = avgHRVSDNNMs {
            if rhr >= 78 && hrv < 35 {
                hints.append("静息心率偏高且 HRV 偏低，倾向阴虚内热或气阴不足，交叉验证时慎用纯温燥")
            } else if rhr <= 58 && hrv < 40 {
                hints.append("静息心率偏低伴 HRV 偏低，倾向阳气不足/气虚，可佐证畏寒乏力")
            } else if hrv >= 55 && (avgSleepHours ?? 7) >= 6.8 {
                hints.append("HRV 与睡眠稳态较好，虚损证据偏弱，可侧重顺时固本")
            }
        } else if let rhr = avgRestingHeartRateBPM {
            if rhr >= 80 {
                hints.append("静息心率均值偏高，需警惕虚热/阴不敛阳或睡眠欠安")
            } else if rhr <= 56 {
                hints.append("静息心率均值偏低，可佐证阳虚或气血不足倾向")
            }
        } else if let hrv = avgHRVSDNNMs, hrv < 30 {
            hints.append("HRV 显著偏低，提示自主神经恢复力弱，宜先安神护眠再攻邪")
        }

        if let sleep = avgSleepHours, sleep < 6.5 {
            hints.append(String(format: "近%d天睡眠均值仅 %.1fh，优先护神安睡，暂缓高强度化湿攻伐", windowDays, sleep))
        }
        if let regularity = sleepRegularityScore, regularity < 55 {
            hints.append("作息波动偏大，心神不安/气虚不敛倾向，建议固定睡醒窗口")
        }
        if let deep = avgDeepSleepHours, deep > 0, deep < 0.8 {
            hints.append("深睡偏少，恢复质量不足，运动强度宜温和")
        }

        if let wrist = avgWristTempDeviationC {
            if wrist >= 0.2 {
                hints.append(String(format: "睡眠腕温偏高 (+%.2f°C)，内热/阴虚佐证增强", wrist))
            } else if wrist <= -0.15 {
                hints.append(String(format: "睡眠腕温偏低 (%.2f°C)，阳虚/寒象佐证增强", wrist))
            }
        }

        if let menstrual = menstrualTrendNote, !menstrual.isEmpty {
            if menstrual.contains("偏多") {
                hints.append("经期量偏多，气虚不固或血热倾向，忌过燥发汗")
            } else if menstrual.contains("偏少") {
                hints.append("经期量偏少/天数短，血虚寒凝倾向，温养宜缓不宜峻")
            } else {
                hints.append("已纳入经期趋势作寒热虚实交叉参考：\(menstrual)")
            }
        }

        var metricBits: [String] = []
        if let rhr = avgRestingHeartRateBPM {
            metricBits.append(String(format: "静息心率 %.0f", rhr))
        }
        if let hrv = avgHRVSDNNMs {
            metricBits.append(String(format: "HRV %.0fms", hrv))
        }
        if let sleep = avgSleepHours {
            metricBits.append(String(format: "睡眠均值 %.1fh", sleep))
        }
        if let regularity = sleepRegularityScore {
            metricBits.append(String(format: "规律度 %.0f", regularity))
        }
        if let wrist = avgWristTempDeviationC {
            metricBits.append(String(format: "腕温%+.2f°C", wrist))
        }

        let summary: String
        if metricBits.isEmpty && (menstrualTrendNote == nil || menstrualTrendNote?.isEmpty == true) {
            summary = "暂无 \(windowDays) 天生理基线"
        } else if metricBits.isEmpty, let menstrual = menstrualTrendNote {
            summary = "\(windowDays)天基线：\(menstrual)"
        } else {
            var line = "\(windowDays)天基线：\(metricBits.joined(separator: " · "))"
            if nightsWithSleepData > 0 {
                line += "（\(nightsWithSleepData)夜）"
            }
            summary = line
        }

        let promptMetrics = metricBits.isEmpty ? "核心指标不足" : metricBits.joined(separator: "，")
        let promptHints = hints.isEmpty
            ? "暂无明确寒热虚实佐证倾向"
            : hints.joined(separator: "；")
        let menstrualPrompt = (menstrualTrendNote?.isEmpty == false)
            ? "；经期：\(menstrualTrendNote!)"
            : ""
        let promptLine = "近\(windowDays)天 HealthKit 生理基线（\(promptMetrics)\(menstrualPrompt)）。交叉验证提示：\(promptHints)"

        return HealthKitBaselineTrend(
            windowDays: windowDays,
            avgRestingHeartRateBPM: avgRestingHeartRateBPM,
            avgHRVSDNNMs: avgHRVSDNNMs,
            avgSleepHours: avgSleepHours,
            sleepHoursStdDev: sleepHoursStdDev,
            avgDeepSleepHours: avgDeepSleepHours,
            sleepRegularityScore: sleepRegularityScore,
            avgWristTempDeviationC: avgWristTempDeviationC,
            menstrualTrendNote: menstrualTrendNote,
            nightsWithSleepData: nightsWithSleepData,
            tcmCrossValidationHints: hints,
            summaryLine: summary,
            promptLine: promptLine
        )
    }

    private static func wristTemperatureType() -> HKQuantityType? {
        if #available(iOS 16.0, *) {
            return HKQuantityType(.appleSleepingWristTemperature)
        }
        return nil
    }
}
