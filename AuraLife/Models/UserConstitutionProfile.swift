import Foundation
import SwiftData

@Model
final class UserConstitutionProfile {
    static let genderOptions = ["未设置", "女", "男"]
    static let ageRangeOptions = ["未设置", "25岁以下", "25-35岁", "36-45岁", "46-55岁", "55岁以上"]
    static let safetyFlagPresets = [
        "备孕/孕期/哺乳期",
        "生理期",
        "控糖/高血糖",
        "痛风/高尿酸",
        "胃酸反流/胃溃疡",
        "高血压",
        "正在服药"
    ]

    var id: UUID
    var gender: String = "未设置"
    var ageRange: String = "未设置"
    var healthSafetyFlags: [String] = []
    var heightCM: Double
    var weightKG: Double
    var targetWeightKG: Double
    var constitutionTags: [String]
    var customSymptoms: [String] = []
    var dietaryPreferences: [String]
    var fitnessPreferences: [String]
    var toleranceNotes: [String] = []
    var constitutionConfidencePercent: Int = 78
    var assessmentMethod: String = "初始建档"
    var needsCalibrationTrial: Bool = false
    var diningEnvironment: String
    var rawReportSummary: String
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        gender: String = "未设置",
        ageRange: String = "未设置",
        healthSafetyFlags: [String] = [],
        heightCM: Double = 176.5,
        weightKG: Double = 85.0,
        targetWeightKG: Double = 75.0,
        constitutionTags: [String] = ["痰湿质78分", "轻微气虚", "肠胃敏感"],
        customSymptoms: [String] = [],
        dietaryPreferences: [String] = ["忌生冷冰饮", "少油腻甜食", "偏爱温热汤羹"],
        fitnessPreferences: [String] = ["室外游泳40min", "讨厌传统跑步有氧", "居家轻抗阻"],
        toleranceNotes: [String] = [],
        constitutionConfidencePercent: Int = 78,
        assessmentMethod: String = "初始建档",
        needsCalibrationTrial: Bool = false,
        diningEnvironment: String = "居家做饭",
        rawReportSummary: String = "",
        updatedAt: Date = .now
    ) {
        self.id = id
        self.gender = gender
        self.ageRange = ageRange
        self.healthSafetyFlags = healthSafetyFlags
        self.heightCM = heightCM
        self.weightKG = weightKG
        self.targetWeightKG = targetWeightKG
        self.constitutionTags = constitutionTags
        self.customSymptoms = customSymptoms
        self.dietaryPreferences = dietaryPreferences
        self.fitnessPreferences = fitnessPreferences
        self.toleranceNotes = toleranceNotes
        self.constitutionConfidencePercent = max(30, min(100, constitutionConfidencePercent))
        self.assessmentMethod = assessmentMethod
        self.needsCalibrationTrial = needsCalibrationTrial
        self.diningEnvironment = diningEnvironment
        self.rawReportSummary = rawReportSummary
        self.updatedAt = updatedAt
    }

    var hasSafetyConstraints: Bool {
        !healthSafetyFlags.isEmpty
    }

    var bmi: Double {
        let heightMeters = heightCM / 100.0
        guard heightMeters > 0 else { return 0 }
        return weightKG / (heightMeters * heightMeters)
    }

    var primaryConstitution: String {
        constitutionTags.first ?? "待辨识体质"
    }
}
