import Foundation

enum RedFlagCategory: String, Sendable {
    case giBleeding = "消化道出血风险"
    case cardiopulmonary = "心肺急症风险"
    case acuteAbdomenOrFever = "急腹症 / 感染高危"
    case neurologicalStroke = "神经 / 卒中急症风险"
    case severeAllergy = "严重过敏 / 气道梗阻风险"
    case pregnancyEmergency = "孕期高危急症风险"
}

struct RedFlagAssessment: Identifiable, Sendable {
    let id = UUID()
    let userInput: String
    let category: RedFlagCategory
    let matchedKeywords: [String]
    let headline: String
    let medicalGuidance: String
    let suggestedDepartment: String
    let falsePositiveHint: String
    let allowsOverrideAsMild: Bool
}

enum RedFlagDetector {
    private static let negationTokens = ["没有", "并非", "未见", "并未", "排除", "不是", "无", "没", "不"]
    private static let clauseDelimiters = CharacterSet(charactersIn: "，。；、！？,.;!? \n\t")

    static func evaluate(input: String) -> RedFlagAssessment? {
        let normalized = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }

        // 1. 卒中 / 急性神经系统红线
        let strokeKeywords = ["突发剧烈头痛", "口角歪斜", "言语不清", "单侧肢体麻木", "半身无力", "单侧无力", "偏瘫"]
        let matchedStroke = strokeKeywords.filter { matchesPositiveKeyword(in: normalized, keyword: $0) }
        if !matchedStroke.isEmpty {
            return RedFlagAssessment(
                userInput: normalized,
                category: .neurologicalStroke,
                matchedKeywords: matchedStroke,
                headline: "检测到急性神经/卒中预警信号，请立即急诊就医",
                medicalGuidance: "突发剧烈头痛、口角歪斜、言语不清或单侧肢体麻木无力属于时间窗极关键的神经急症信号，请立即静卧休息并拨打急救电话或前往急诊。",
                suggestedDepartment: "建议科室与检查：急诊科 / 神经内科 · 头颅 CT 与卒中绿色通道",
                falsePositiveHint: "请勿自行饮用热茶、按摩或尝试运动，以免延误黄金救治时间。",
                allowsOverrideAsMild: false
            )
        }

        // 2. 严重过敏 / 喉头水肿红线
        let allergyKeywords = ["喉咙发紧", "喉头水肿", "全身风团", "过敏喘息", "过敏休克", "呼吸哮鸣"]
        let matchedAllergy = allergyKeywords.filter { matchesPositiveKeyword(in: normalized, keyword: $0) }
        if !matchedAllergy.isEmpty {
            return RedFlagAssessment(
                userInput: normalized,
                category: .severeAllergy,
                matchedKeywords: matchedAllergy,
                headline: "检测到严重过敏/气道风险信号，请立即停止进食并就医",
                medicalGuidance: "喉咙发紧、喉头水肿、全身风团或呼吸哮鸣可能提示急性过敏反应或气道受累，请立即停用一切可疑食物与代茶饮，及时急诊处理。",
                suggestedDepartment: "建议科室与检查：急诊科 · 抗过敏抢救与气道评估",
                falsePositiveHint: "若伴有声音嘶哑或吞咽困难，请立即拨打 120。",
                allowsOverrideAsMild: false
            )
        }

        // 3. 孕期高危急症红线
        let pregnancyKeywords = ["孕期出血", "怀孕出血", "孕妇腹痛", "孕期剧烈腹痛", "胎动异常", "见红腹痛"]
        let matchedPregnancy = pregnancyKeywords.filter { matchesPositiveKeyword(in: normalized, keyword: $0) }
        if !matchedPregnancy.isEmpty {
            return RedFlagAssessment(
                userInput: normalized,
                category: .pregnancyEmergency,
                matchedKeywords: matchedPregnancy,
                headline: "检测到孕期急症预警信号，请立即产科排查",
                medicalGuidance: "孕期出现出血、腹痛或胎动异常属于产科高危信号，请立即卧床静养并联系产科急诊评估，不可自行食疗或导引。",
                suggestedDepartment: "建议科室与检查：产科急诊 · 胎心监护与超声检查",
                falsePositiveHint: "前往医院途中保持平卧或左侧卧，减少颠簸。",
                allowsOverrideAsMild: false
            )
        }

        // 4. 消化道出血高危信号（若用户明确在问句中说明“刚吃了猪血/铁剂所以黑便”，允许放行）
        let giKeywords = ["黑便", "大便发黑", "大便黑", "柏油样", "柏油便", "便血", "带血", "拉血", "吐血", "呕血"]
        let matchedGI = giKeywords.filter { matchesPositiveKeyword(in: normalized, keyword: $0) }
        if !matchedGI.isEmpty {
            return RedFlagAssessment(
                userInput: normalized,
                category: .giBleeding,
                matchedKeywords: matchedGI,
                headline: "检测到消化道出血高危信号，暂不建议自行食疗",
                medicalGuidance: "出现黑便、柏油样便或便血/呕血属于器质性红线信号，不能当作单纯“湿热”或“积食”用饮食压制，建议今天尽快线下医院排查原因。",
                suggestedDepartment: "建议科室与检查：消化内科 · 大便潜血试验 + 血常规",
                falsePositiveHint: "排查提示：若过去 48 小时内曾食用猪血/鸭血、动物肝脏、大量黑芝麻或服用铁剂/铋剂（如枸橼酸铋钾），也可能造成大便发黑。",
                allowsOverrideAsMild: true
            )
        }

        // 5. 心肺急症信号
        let cardiopulmonaryKeywords = ["胸痛", "胸闷气短", "压榨性胸痛", "喘不上气", "呼吸困难", "心悸出冷汗", "眼前发黑", "晕厥"]
        let matchedCP = cardiopulmonaryKeywords.filter { matchesPositiveKeyword(in: normalized, keyword: $0) }
        if !matchedCP.isEmpty {
            return RedFlagAssessment(
                userInput: normalized,
                category: .cardiopulmonary,
                matchedKeywords: matchedCP,
                headline: "检测到心肺急症预警信号，请立即停止运动",
                medicalGuidance: "胸痛、明显胸闷气短、呼吸困难或伴冷汗/晕厥需优先排除心肺急性问题，请立即原地静坐休息，避免任何导引、游泳或抗阻训练。",
                suggestedDepartment: "建议科室与检查：急诊科 / 心内科 · 心电图 + 心肌酶排查",
                falsePositiveHint: "若仅为轻微久坐叹气感或明确情绪压力所致，建议仍先休息观察，持续不缓解请及时就医。",
                allowsOverrideAsMild: false
            )
        }

        // 6. 急腹症 / 高热信号
        let acuteKeywords = ["剧烈腹痛", "绞痛", "肚子剧痛", "高烧", "高热", "38.5", "39度", "突发剧烈腰痛", "剧烈腰痛", "视物旋转", "喷射性呕吐"]
        let matchedAcute = acuteKeywords.filter { matchesPositiveKeyword(in: normalized, keyword: $0) }
        if !matchedAcute.isEmpty {
            return RedFlagAssessment(
                userInput: normalized,
                category: .acuteAbdomenOrFever,
                matchedKeywords: matchedAcute,
                headline: "检测到急症/高热红线信号，请优先线下就医",
                medicalGuidance: "剧烈腹痛、突发剧烈腰痛、持续高热或视物旋转可能涉及阑尾炎、胆囊炎、泌尿系结石或急性感染，AI 食养方案不能替代医疗诊断。",
                suggestedDepartment: "建议科室与检查：急诊科 / 消化科 / 泌尿外科 · 血常规与超声排查",
                falsePositiveHint: "在明确诊断前请暂缓进补、姜茶或剧烈活动，少量温水小口抿服即可。",
                allowsOverrideAsMild: false
            )
        }

        return nil
    }

    /// 过滤局部否定前缀（如「没有黑便」「不发烧」「胸不闷」），仅当存在至少一处正向出现时返回 true。
    static func matchesPositiveKeyword(in text: String, keyword: String) -> Bool {
        var searchStart = text.startIndex
        while let range = text.range(of: keyword, range: searchStart..<text.endIndex) {
            let prefixStart = text.index(range.lowerBound, offsetBy: -6, limitedBy: text.startIndex) ?? text.startIndex
            var clausePrefix = String(text[prefixStart..<range.lowerBound])
            if let lastDelimiter = clausePrefix.unicodeScalars.lastIndex(where: { clauseDelimiters.contains($0) }) {
                let afterIndex = clausePrefix.unicodeScalars.index(after: lastDelimiter)
                clausePrefix = String(clausePrefix.unicodeScalars[afterIndex...])
            }
            let hasNegation = negationTokens.contains { clausePrefix.contains($0) }
            if !hasNegation {
                return true
            }
            searchStart = range.upperBound
        }
        return false
    }
}
