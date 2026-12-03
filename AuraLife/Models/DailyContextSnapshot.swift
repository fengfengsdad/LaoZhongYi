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
    var userReportedSymptoms: [String]
    var recoveryPhase: String
    var therapeuticPrinciple: String = "健脾化湿、温阳理气，循序渐进减重"
    var recentVibeEventsJSON: String = ""
    var lastQuickMoodTag: String = ""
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
        self.userReportedSymptoms = userReportedSymptoms
        self.recoveryPhase = recoveryPhase
        self.therapeuticPrinciple = therapeuticPrinciple
        self.regimenPhase = regimenPhase
        self.actionCards = actionCards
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

    var recentVibeEvents: [AuraBalanceEvent] {
        get {
            guard let data = recentVibeEventsJSON.data(using: .utf8), !recentVibeEventsJSON.isEmpty else {
                return []
            }
            return (try? JSONDecoder().decode([AuraBalanceEvent].self, from: data)) ?? []
        }
        set {
            let valid = newValue.filter { $0.decayWeight(at: .now) > 0.02 }.suffix(8)
            if let data = try? JSONEncoder().encode(Array(valid)),
               let text = String(data: data, encoding: .utf8) {
                recentVibeEventsJSON = text
            } else {
                recentVibeEventsJSON = ""
            }
        }
    }

    func appendVibeEvent(_ event: AuraBalanceEvent) {
        var list = recentVibeEvents.filter { $0.decayWeight(at: .now) > 0.02 }
        list.append(event)
        recentVibeEvents = list
    }
}
