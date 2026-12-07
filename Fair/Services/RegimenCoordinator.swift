import Foundation
import SwiftData
import SwiftUI

struct DailyRolloverResult {
    let todaySnapshot: DailyContextSnapshot
    let wasCreatedForNewDay: Bool
    let previousTempC: Double?
    let previousCondition: String?
}

@MainActor
enum RegimenCoordinator {
    /// 冷启动或跨日回到前台时，确保存在「今日」快照，避免显示昨日已勾选的旧卡与通知断档。
    static func ensureTodaySnapshot(
        in context: ModelContext,
        profile: UserConstitutionProfile?,
        activePhase: RegimenPhase?,
        existingSnapshots: [DailyContextSnapshot]
    ) -> DailyRolloverResult {
        let calendar = Calendar.current
        let now = Date.now

        if let existingToday = existingSnapshots.first(where: { calendar.isDate($0.date, inSameDayAs: now) }) {
            return DailyRolloverResult(
                todaySnapshot: existingToday,
                wasCreatedForNewDay: false,
                previousTempC: nil,
                previousCondition: nil
            )
        }

        let latestPast = existingSnapshots.sorted(by: { $0.date > $1.date }).first
        let phase = activePhase ?? latestPast?.regimenPhase
        let solar = SolarTermCalculator.term(for: now)

        let newSnapshot = DailyContextSnapshot(
            date: now,
            weatherTempC: latestPast?.weatherTempC ?? 24.0,
            weatherApparentTempC: latestPast?.weatherApparentTempC ?? (latestPast?.weatherTempC ?? 24.0),
            weatherCondition: latestPast?.weatherCondition ?? "晴",
            city: latestPast?.city ?? "深圳",
            weatherHumidity: latestPast?.weatherHumidity ?? 68.0,
            weatherDewPointC: latestPast?.weatherDewPointC ?? 16.0,
            weatherPressureHpa: latestPast?.weatherPressureHpa ?? 1013.0,
            weatherTempDelta24hC: latestPast?.weatherTempDelta24hC ?? 0.0,
            weatherWindSpeedKmh: latestPast?.weatherWindSpeedKmh ?? 9.0,
            weatherSource: latestPast?.weatherSource ?? "沿用昨日",
            solarTermName: solar.name,
            userReportedSymptoms: [],
            recoveryPhase: phase?.badgeText(for: now) ?? (latestPast?.recoveryPhase ?? "日常顺时固本期"),
            therapeuticPrinciple: phase?.therapeuticPrinciple ?? (latestPast?.therapeuticPrinciple ?? "健脾化湿、温阳理气，循序渐进减重"),
            regimenPhase: phase
        )
        context.insert(newSnapshot)

        let profileContext = profile.map(AIProfileContext.init(profile:))
        let snapshotContext = AISnapshotContext(snapshot: newSnapshot)
        let plan = AIService.offlineMultiDayPlan(daysCount: 1, profile: profileContext, snapshot: snapshotContext)

        let diningEnv = profile?.diningEnvironment ?? "居家做饭"
        let dietPrefs = profile?.dietaryPreferences ?? []
        let safetyFlags = profile?.healthSafetyFlags ?? []

        var newCards: [ActionCard] = []
        if let firstDay = plan.days.first {
            for (index, rawPayload) in firstDay.cards.enumerated() {
                let adapted = DietaryAdaptationHelper.adaptPayload(
                    rawPayload,
                    diningEnvironment: diningEnv,
                    dietaryPreferences: dietPrefs,
                    healthSafetyFlags: safetyFlags
                )
                let card = ActionCard(
                    category: adapted.resolvedCategory,
                    timeSlot: adapted.timeSlot,
                    title: adapted.title,
                    actionDetail: adapted.actionDetail,
                    reasoning: adapted.clampedReasoning,
                    corePrinciple: adapted.corePrinciple,
                    flexibleSwapHint: adapted.flexibleSwapHint,
                    isCompleted: false,
                    sortOrder: index,
                    snapshot: newSnapshot
                )
                context.insert(card)
                newCards.append(card)
            }
        }
        newSnapshot.actionCards = newCards

        let log = ChatAdjustmentLog(
            userInput: "跨日顺时自动续排",
            aiSummary: "已沿用「\(phase?.phaseName ?? "日常顺时固本期")」生成今日 \(newCards.count) 项顺时安排",
            affectedCardTitles: newCards.map(\.title),
            wasApplied: true
        )
        context.insert(log)
        try? context.save()

        return DailyRolloverResult(
            todaySnapshot: newSnapshot,
            wasCreatedForNewDay: true,
            previousTempC: latestPast?.weatherTempC,
            previousCondition: latestPast?.weatherCondition
        )
    }

    /// 跨日拉取实时天气后，如监测到显著降温/升温或转雨雪大风，仅温和微调未完成卡片。
    static func evaluateMorningWeatherShift(
        todaySnapshot: DailyContextSnapshot,
        previousTempC: Double?,
        previousCondition: String?,
        profile: UserConstitutionProfile?,
        in context: ModelContext
    ) -> String? {
        let uncompleted = todaySnapshot.sortedCards.filter { !$0.isCompleted }
        guard !uncompleted.isEmpty else { return nil }

        let tempDelta = previousTempC.map { todaySnapshot.weatherTempC - $0 } ?? 0
        let prevAdverse = previousCondition.map { $0.contains("雨") || $0.contains("雪") || $0.contains("风") } ?? false
        let nowAdverse = todaySnapshot.weatherCondition.contains("雨")
            || todaySnapshot.weatherCondition.contains("雪")
            || todaySnapshot.weatherCondition.contains("风")

        let significantDrop = tempDelta <= -5.0
        let significantRise = tempDelta >= 6.0
        let turnedAdverse = !prevAdverse && nowAdverse

        guard significantDrop || significantRise || turnedAdverse else {
            return nil
        }

        let profileContext = profile.map(AIProfileContext.init(profile:))
        let snapshotContext = AISnapshotContext(snapshot: todaySnapshot)
        let plan = AIService.offlineMultiDayPlan(daysCount: 1, profile: profileContext, snapshot: snapshotContext)
        guard let plannedCards = plan.days.first?.cards, !plannedCards.isEmpty else { return nil }

        let diningEnv = profile?.diningEnvironment ?? "居家做饭"
        let dietPrefs = profile?.dietaryPreferences ?? []
        let safetyFlags = profile?.healthSafetyFlags ?? []

        var updatedTitles: [String] = []
        for card in uncompleted {
            let candidate: AIPlannedCardPayload?
            if card.sortOrder >= 0 && card.sortOrder < plannedCards.count {
                candidate = plannedCards[card.sortOrder]
            } else {
                candidate = plannedCards.first(where: { $0.resolvedCategory == card.category })
            }
            guard let raw = candidate else { continue }
            let adapted = DietaryAdaptationHelper.adaptPayload(
                raw,
                diningEnvironment: diningEnv,
                dietaryPreferences: dietPrefs,
                healthSafetyFlags: safetyFlags
            )
            card.title = adapted.title
            card.actionDetail = adapted.actionDetail
            card.reasoning = adapted.clampedReasoning
            if !adapted.corePrinciple.isEmpty {
                card.corePrinciple = adapted.corePrinciple
            }
            if !adapted.flexibleSwapHint.isEmpty {
                card.flexibleSwapHint = adapted.flexibleSwapHint
            }
            updatedTitles.append(card.title)
        }

        let notice: String
        if significantDrop {
            notice = "晨起气候感知：较昨日降温 \(Int(abs(tempDelta).rounded()))°C，已顺时微调今日未完成安排"
        } else if significantRise {
            notice = "晨起气候感知：较昨日升温 \(Int(tempDelta.rounded()))°C，已顺时微调今日未完成安排"
        } else {
            notice = "晨起气候感知：今日转为「\(todaySnapshot.weatherCondition)」，已自动调整户外与食养建议"
        }

        let log = ChatAdjustmentLog(
            userInput: "晨起气候变化自动微调",
            aiSummary: notice,
            affectedCardTitles: updatedTitles,
            wasApplied: true
        )
        context.insert(log)
        try? context.save()
        return notice
    }

    /// 画像编辑（忌口、就餐场景、安全闸门等）保存后，按最新约束刷新今日未完成卡片，保留已完成记录。
    @discardableResult
    static func refreshUncompletedCardsForProfileChange(
        profile: UserConstitutionProfile,
        todaySnapshot: DailyContextSnapshot,
        in context: ModelContext
    ) -> Int {
        let uncompleted = todaySnapshot.sortedCards.filter { !$0.isCompleted }
        guard !uncompleted.isEmpty else { return 0 }

        let profileContext = AIProfileContext(profile: profile)
        let snapshotContext = AISnapshotContext(snapshot: todaySnapshot)
        let plan = AIService.offlineMultiDayPlan(daysCount: 1, profile: profileContext, snapshot: snapshotContext)
        guard let plannedCards = plan.days.first?.cards, !plannedCards.isEmpty else { return 0 }

        var updatedTitles: [String] = []
        for card in uncompleted {
            let candidate: AIPlannedCardPayload?
            if card.sortOrder >= 0 && card.sortOrder < plannedCards.count {
                candidate = plannedCards[card.sortOrder]
            } else {
                candidate = plannedCards.first(where: { $0.resolvedCategory == card.category })
            }
            guard let raw = candidate else { continue }
            let adapted = DietaryAdaptationHelper.adaptPayload(
                raw,
                diningEnvironment: profile.diningEnvironment,
                dietaryPreferences: profile.dietaryPreferences,
                healthSafetyFlags: profile.healthSafetyFlags
            )
            card.title = adapted.title
            card.actionDetail = adapted.actionDetail
            card.reasoning = adapted.clampedReasoning
            if !adapted.corePrinciple.isEmpty {
                card.corePrinciple = adapted.corePrinciple
            }
            if !adapted.flexibleSwapHint.isEmpty {
                card.flexibleSwapHint = adapted.flexibleSwapHint
            }
            updatedTitles.append(card.title)
        }

        let log = ChatAdjustmentLog(
            userInput: "更新画像与安全约束后刷新今日安排",
            aiSummary: "已依据最新忌口、就餐场景与安全闸门刷新 \(updatedTitles.count) 项未完成安排",
            affectedCardTitles: updatedTitles,
            wasApplied: true
        )
        context.insert(log)
        try? context.save()
        return updatedTitles.count
    }

    /// 统一处理「今日」与「调养」两个入口的周期复诊转段逻辑，避免状态不一致。
    static func applyPhaseTransition(
        currentPhase: RegimenPhase,
        snapshot: DailyContextSnapshot,
        profile: UserConstitutionProfile?,
        outcome: FollowUpOutcome,
        userNote: String,
        response: AIPhaseTransitionResponse,
        source: AIServiceSource,
        in context: ModelContext
    ) {
        let baseDay = Calendar.current.startOfDay(for: snapshot.date)
        let boundary = response.newPhaseSpec.dietaryBoundary

        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
            let targetPhase: RegimenPhase
            if response.transitionDecision == "extendCurrentStage" {
                currentPhase.therapeuticPrinciple = response.newPhaseSpec.therapeuticPrinciple
                currentPhase.exitCriteria = response.newPhaseSpec.exitCriteria
                currentPhase.nextStageHint = response.newPhaseSpec.nextStageHint
                currentPhase.plannedDays = max(currentPhase.plannedDays, response.newPhaseSpec.normalizedPlannedDays)
                currentPhase.greenLightFoods = boundary.greenLightFoods
                currentPhase.yellowLightFoods = boundary.yellowLightLimit
                currentPhase.redLightFoods = boundary.redLightAvoid
                currentPhase.dietaryFlexibilityNote = boundary.flexibilityNote
                currentPhase.status = .active
                currentPhase.lastFollowUpDate = .now
                currentPhase.updatedAt = .now
                targetPhase = currentPhase
            } else {
                currentPhase.status = .completed
                currentPhase.lastFollowUpDate = .now
                currentPhase.updatedAt = .now

                let newPhase = RegimenPhase(
                    stageKind: response.newPhaseSpec.resolvedStageKind,
                    phaseName: response.newPhaseSpec.phaseName,
                    therapeuticPrinciple: response.newPhaseSpec.therapeuticPrinciple,
                    exitCriteria: response.newPhaseSpec.exitCriteria,
                    nextStageHint: response.newPhaseSpec.nextStageHint,
                    startDate: baseDay,
                    plannedDays: response.newPhaseSpec.normalizedPlannedDays,
                    status: .active,
                    triggerSummary: "复诊评估（\(outcome.title)）",
                    greenLightFoods: boundary.greenLightFoods,
                    yellowLightFoods: boundary.yellowLightLimit,
                    redLightFoods: boundary.redLightAvoid,
                    dietaryFlexibilityNote: boundary.flexibilityNote
                )
                context.insert(newPhase)
                targetPhase = newPhase
            }

            snapshot.regimenPhase = targetPhase
            snapshot.therapeuticPrinciple = targetPhase.therapeuticPrinciple
            snapshot.recoveryPhase = targetPhase.badgeText(for: snapshot.date)
            snapshot.userReportedSymptoms = response.remainingSymptoms

            for existingCard in snapshot.actionCards {
                context.delete(existingCard)
            }
            snapshot.actionCards.removeAll()

            let diningEnv = profile?.diningEnvironment ?? "居家做饭"
            let dietPrefs = profile?.dietaryPreferences ?? []
            let safetyFlags = profile?.healthSafetyFlags ?? []

            var newCards: [ActionCard] = []
            for (index, rawPayload) in response.cards.enumerated() {
                let payload = DietaryAdaptationHelper.adaptPayload(
                    rawPayload,
                    diningEnvironment: diningEnv,
                    dietaryPreferences: dietPrefs,
                    healthSafetyFlags: safetyFlags
                )
                let card = ActionCard(
                    category: payload.resolvedCategory,
                    timeSlot: payload.timeSlot,
                    title: payload.title,
                    actionDetail: payload.actionDetail,
                    reasoning: payload.clampedReasoning,
                    corePrinciple: payload.corePrinciple,
                    flexibleSwapHint: payload.flexibleSwapHint,
                    isCompleted: false,
                    sortOrder: index,
                    snapshot: snapshot
                )
                context.insert(card)
                newCards.append(card)
            }
            snapshot.actionCards = newCards

            let trimmedNote = userNote.trimmingCharacters(in: .whitespacesAndNewlines)
            let noteSuffix = trimmedNote.isEmpty ? "" : " · \(trimmedNote)"
            let log = ChatAdjustmentLog(
                userInput: "阶段复诊：\(outcome.title)\(noteSuffix)",
                aiSummary: "[\(source.rawValue)] \(response.clinicalAssessment)",
                affectedCardTitles: newCards.map(\.title),
                wasApplied: true
            )
            context.insert(log)

            let evolution = response.evolutionSpec
            if let profile {
                if evolution.shouldUpdateProfile && !evolution.updatedConstitutionTags.isEmpty {
                    profile.constitutionTags = evolution.updatedConstitutionTags
                }
                if outcome == .improved {
                    profile.constitutionConfidencePercent = min(95, profile.constitutionConfidencePercent + 12)
                    if profile.constitutionConfidencePercent >= 82 {
                        profile.needsCalibrationTrial = false
                    }
                } else if outcome == .persistingOrWorse {
                    profile.constitutionConfidencePercent = max(55, profile.constitutionConfidencePercent - 4)
                    profile.needsCalibrationTrial = true
                }
                let trimmedTolerance = evolution.toleranceNote.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedTolerance.isEmpty && !profile.toleranceNotes.contains(trimmedTolerance) {
                    profile.toleranceNotes.append(trimmedTolerance)
                    if profile.toleranceNotes.count > 6 {
                        profile.toleranceNotes.removeFirst(profile.toleranceNotes.count - 6)
                    }
                }
                profile.updatedAt = .now
            }

            let snapshotTags = evolution.updatedConstitutionTags.isEmpty
                ? (profile?.constitutionTags ?? [])
                : evolution.updatedConstitutionTags

            let record = ConstitutionEvolutionRecord(
                date: .now,
                phaseName: targetPhase.phaseName,
                stageKind: targetPhase.stageKind,
                therapeuticPrinciple: targetPhase.therapeuticPrinciple,
                outcomeTitle: outcome.title,
                clinicalNote: response.clinicalAssessment,
                constitutionSnapshotTags: snapshotTags,
                deltaSummary: evolution.deltaSummary,
                toleranceNote: evolution.toleranceNote
            )
            context.insert(record)

            try? context.save()
        }
    }
}
