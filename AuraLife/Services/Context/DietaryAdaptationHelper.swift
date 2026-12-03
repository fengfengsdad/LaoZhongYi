import Foundation

struct DietaryConstraints: Sendable {
    let avoidSeafood: Bool
    let vegetarian: Bool
    let avoidDairy: Bool
    let avoidEgg: Bool
    let avoidRedMeat: Bool
    let avoidSpicyOrGinger: Bool
    let avoidNuts: Bool
    let isPregnantOrNursing: Bool
    let isMenstrual: Bool
    let needsLowGI: Bool
    let hasGout: Bool
    let hasReflux: Bool
    let hasHypertension: Bool

    init(preferences: [String], healthSafetyFlags: [String] = []) {
        let joined = (preferences + healthSafetyFlags).joined(separator: " ")
        self.avoidSeafood = joined.contains("海鲜") || joined.contains("虾") || joined.contains("鱼") || joined.contains("蟹")
        self.vegetarian = joined.contains("素食")
        self.avoidDairy = joined.contains("乳") || joined.contains("奶")
        self.avoidEgg = joined.contains("忌蛋") || joined.contains("鸡蛋过敏")
        self.avoidRedMeat = joined.contains("牛羊") || joined.contains("红肉") || joined.contains("不吃肉")
        self.avoidSpicyOrGinger = joined.contains("忌姜") || joined.contains("忌葱蒜")
        self.avoidNuts = joined.contains("坚果") || joined.contains("花生") || joined.contains("核桃") || joined.contains("杏仁")
        self.isPregnantOrNursing = joined.contains("孕") || joined.contains("哺乳")
        self.isMenstrual = joined.contains("生理期") || joined.contains("经期")
        self.needsLowGI = joined.contains("控糖") || joined.contains("高血糖") || joined.contains("糖尿") || joined.contains("低升糖")
        self.hasGout = joined.contains("痛风") || joined.contains("高尿酸") || joined.contains("尿酸")
        self.hasReflux = joined.contains("反流") || joined.contains("反酸") || joined.contains("胃溃疡")
        self.hasHypertension = joined.contains("高血压")
    }
}

enum DietaryAdaptationHelper {
    static func adaptCard(
        title: String,
        detail: String,
        reasoning: String,
        timeSlot: String,
        diningEnvironment: String,
        dietaryPreferences: [String],
        healthSafetyFlags: [String] = []
    ) -> (title: String, detail: String, reasoning: String) {
        let constraints = DietaryConstraints(preferences: dietaryPreferences, healthSafetyFlags: healthSafetyFlags)
        var newTitle = title
        var newDetail = detail
        var newReasoning = reasoning

        // 1. 外卖 / 食堂真实可执行方案改写（严禁要求现炖 40 分钟或开火炒药材）
        if diningEnvironment == "外卖" || diningEnvironment == "食堂" {
            let envLabel = diningEnvironment
            if timeSlot.contains("07:") || timeSlot.contains("08:") || timeSlot.contains("09:") {
                if newTitle.contains("焦米") || newTitle.contains("温胃") || newTitle.contains("姜") {
                    newTitle = "小米南瓜粥配水煮蛋 + 餐后冲泡陈皮姜茶包"
                    newDetail = "\(envLabel)/便利店点温热小米粥 + 水煮蛋 1 个；餐后半小时用办公室热水冲泡独立陈皮姜茶包，忌空腹猛灌。"
                } else if newTitle.contains("荷叶") || newTitle.contains("淡饮") {
                    newTitle = "温热燕麦杂粮粥 + 水煮蛋 · 餐后荷叶薏米茶包"
                    newDetail = "\(envLabel)/便利店选温热杂粮粥配鸡蛋；餐后用独立炒薏米荷叶茶包热水冲泡，不去加糖或冰镇。"
                } else if newTitle.contains("黄芪") || newTitle.contains("红枣") || newTitle.contains("茯苓") || newTitle.contains("白术") {
                    newTitle = "热豆浆/小米粥配蒸蛋 + 餐后健脾代茶包"
                    newDetail = "\(envLabel)买温热小米粥或无糖热豆浆配蛋类先垫胃，餐后热水冲泡茯苓陈皮独立茶包。"
                }
            } else if timeSlot.contains("12:") || timeSlot.contains("13:") {
                if newTitle.contains("炖") || newTitle.contains("冬瓜薏米瘦肉") || newTitle.contains("芡实") || newTitle.contains("清蒸鲈鱼") {
                    newTitle = envLabel == "外卖"
                        ? "清汤鸡丝米粉 / 去皮白切鸡饭（备注少油免辣）"
                        : "食堂清蒸蛋白 + 白灼时蔬 + 半碗杂粮饭"
                    newDetail = envLabel == "外卖"
                        ? "外卖选清汤非油炸主食或去皮白切鸡饭，备注「少油少盐免辣、不要冰饮」，油多菜品先用热汤涮去浮油。"
                        : "食堂打菜优先清蒸/白灼菜式配半碗米饭，避开红烧油炸与冰饮，七分饱停筷。"
                } else if newTitle.contains("暖胃粥") || newTitle.contains("小米") {
                    newTitle = "温热山药瘦肉粥 / 鸡丝汤面（备注免辣少油）"
                    newDetail = "\(envLabel)点软烂热汤面或山药瘦肉粥，备注「不放辣椒花椒、少油温热」，避开生冷凉菜。"
                }
            } else if timeSlot.contains("18:") || timeSlot.contains("19:") {
                if newTitle.contains("汤") || newTitle.contains("蒸蛋") || newTitle.contains("虾仁") {
                    newTitle = envLabel == "外卖"
                        ? "菌菇豆腐鸡丝汤 / 轻食温热鸡肉碗（少主食）"
                        : "食堂豆腐蔬菜汤 + 清蒸蛋白（少油少主食）"
                    newDetail = "\(envLabel)晚餐选清汤高蛋白配绿叶菜，主食减半或换成一小块蒸南瓜，19:30 前吃完。"
                }
            }
        }

        // 2. 忌口绝对禁止与食材安全替换
        if constraints.vegetarian {
            newTitle = replaceProteinTokens(
                in: newTitle,
                targets: ["瘦肉", "鸡胸肉", "鸡丝", "鸡腿", "排骨", "白切鸡", "鲜虾", "虾仁", "鲈鱼", "鱼虾", "鱼"],
                replacement: "嫩豆腐菌菇"
            )
            newDetail = replaceProteinTokens(
                in: newDetail,
                targets: ["瘦肉片 120g", "瘦肉 150g", "瘦肉 120g", "瘦肉丝 60g", "瘦肉片 80g", "清蒸鸡胸肉 100g", "鸡胸肉", "鸡丝", "去皮白切鸡饭", "白切鸡", "虾仁 100g", "虾仁 80g", "鲜虾", "鲈鱼 180g", "鲈鱼 160g", "鱼虾 150g", "鲈鱼", "鱼虾", "排骨", "瘦肉"],
                replacement: "嫩豆腐与香菇菌菇 150g"
            )
            if constraints.avoidEgg {
                newTitle = replaceProteinTokens(in: newTitle, targets: ["水煮蛋", "蒸蛋", "滑蛋", "鸡蛋"], replacement: "无糖热豆浆")
                newDetail = replaceProteinTokens(in: newDetail, targets: ["水煮蛋 1 个", "水煮蛋", "蒸滑蛋", "鸡蛋 2 个", "蛋类", "鸡蛋"], replacement: "温热豆制品或无糖豆浆")
            }
        } else {
            if constraints.avoidSeafood {
                newTitle = replaceProteinTokens(in: newTitle, targets: ["清蒸鲜虾", "清蒸鲈鱼", "虾仁", "鲜虾", "鲈鱼", "海带", "鱼虾"], replacement: "去皮鸡胸/嫩豆腐")
                newDetail = replaceProteinTokens(in: newDetail, targets: ["清蒸鱼虾 150g", "虾仁 100g", "虾仁 80g", "鲈鱼 180g", "鲈鱼", "虾仁", "鲜虾", "海带"], replacement: "去皮鸡胸肉或嫩豆腐")
            }
            if constraints.avoidRedMeat {
                newTitle = replaceProteinTokens(in: newTitle, targets: ["瘦肉", "排骨", "牛肉", "羊肉"], replacement: "去皮鸡胸肉")
                newDetail = replaceProteinTokens(in: newDetail, targets: ["瘦肉片 120g", "瘦肉 150g", "瘦肉 120g", "瘦肉丝 60g", "瘦肉片 80g", "排骨", "瘦肉"], replacement: "鸡胸肉或嫩豆腐")
            }
            if constraints.avoidEgg {
                newTitle = replaceProteinTokens(in: newTitle, targets: ["蒸滑蛋", "蒸蛋", "水煮蛋", "鸡蛋"], replacement: "嫩豆腐")
                newDetail = replaceProteinTokens(in: newDetail, targets: ["水煮蛋 1 个", "水煮蛋", "鸡蛋 2 个", "蒸滑蛋", "蛋虾", "蛋类"], replacement: "嫩豆腐或去皮鸡丝")
            }
        }

        if constraints.avoidDairy {
            newTitle = newTitle.replacingOccurrences(of: "牛奶", with: "温热无糖豆浆")
            newDetail = newDetail.replacingOccurrences(of: "牛奶", with: "温热无糖豆浆")
        }

        if constraints.avoidSpicyOrGinger {
            newTitle = newTitle.replacingOccurrences(of: "生姜", with: "陈皮")
            newTitle = newTitle.replacingOccurrences(of: "姜丝", with: "陈皮丝")
            newDetail = newDetail.replacingOccurrences(of: "老姜 2 片 + ", with: "干山药片 10g + ")
            newDetail = newDetail.replacingOccurrences(of: "老姜 1 片 + ", with: "干山药片 8g + ")
            newDetail = newDetail.replacingOccurrences(of: "生姜 2 片、", with: "茯苓 5g、")
            newDetail = newDetail.replacingOccurrences(of: "姜丝", with: "少许陈皮丝")
            newDetail = newDetail.replacingOccurrences(of: "姜葱", with: "少许陈皮")
        }

        if constraints.avoidNuts {
            newTitle = newTitle.replacingOccurrences(of: "原味坚果", with: "水煮蛋")
            newTitle = newTitle.replacingOccurrences(of: "坚果", with: "水煮蛋")
            newDetail = newDetail.replacingOccurrences(of: "原味坚果", with: "水煮蛋或无糖豆浆")
            newDetail = newDetail.replacingOccurrences(of: "坚果", with: "水煮蛋或无糖豆浆")
        }

        // 3. 第 0.5 层临床安全闸门适配
        if constraints.isPregnantOrNursing {
            newTitle = replaceProteinTokens(
                in: newTitle,
                targets: ["炒薏米焦米水", "炒薏米茯苓祛湿茶", "红枣炒薏米饮", "炒薏米", "薏米", "冬瓜荷叶淡饮", "荷叶淡饮", "荷叶", "焦米水"],
                replacement: "山药陈皮温饮"
            )
            newDetail = replaceProteinTokens(
                in: newDetail,
                targets: ["炒薏米 20g、", "炒薏米 15g + ", "炒薏米 15g、", "炒薏米 15g", "炒薏米", "薏米", "干荷叶 2g", "荷叶 2g", "荷叶"],
                replacement: "干山药片 10g"
            )
            if !newDetail.contains("孕哺期") {
                newDetail += "（孕哺期已避开薏米与活血类茶材）"
            }
        }

        if constraints.isMenstrual {
            newTitle = newTitle.replacingOccurrences(of: "冬瓜荷叶淡饮", with: "红枣桂圆陈皮温饮")
            newTitle = newTitle.replacingOccurrences(of: "荷叶", with: "红枣陈皮")
            newDetail = newDetail.replacingOccurrences(of: "苦瓜", with: "温热绿叶菜")
            if !newDetail.contains("生理期") {
                newDetail += "（生理期忌寒凉冰冷，保持饮食温润）"
            }
        }

        if constraints.needsLowGI {
            newTitle = replaceProteinTokens(
                in: newTitle,
                targets: ["小米南瓜粥", "温热小米山药粥", "温热小米粥", "小米粥", "温热白粥", "软白米粥", "白米汤", "白粥"],
                replacement: "无糖热豆浆配杂粮蛋蔬"
            )
            newDetail = replaceProteinTokens(
                in: newDetail,
                targets: ["温热小米山药粥", "温热小米南瓜粥", "温热小米粥", "小米南瓜粥", "小米粥", "温热软白米粥/焦米汤", "温热白粥", "半碗白粥", "白粥"],
                replacement: "无糖热豆浆配水煮蛋与少量蒸荞麦/燕麦"
            )
            if !newDetail.contains("控糖") {
                newDetail += "（控糖期建议先吃蔬菜与蛋白，再吃少量低 GI 杂粮）"
            }
        }

        if constraints.hasGout {
            newTitle = replaceProteinTokens(
                in: newTitle,
                targets: ["冬瓜薏米瘦肉温汤", "白萝卜陈皮瘦肉暖汤", "猴头菇山药鸡肉温羹", "山药排骨/鸡腿温汤", "瘦肉温汤", "瘦肉暖汤", "虾仁", "鲜虾", "鲈鱼", "鱼虾", "菌菇", "排骨"],
                replacement: "清蒸鸡胸或嫩豆腐蛋羹"
            )
            newDetail = replaceProteinTokens(
                in: newDetail,
                targets: ["瘦肉片 120g", "瘦肉 150g", "瘦肉 120g", "瘦肉 80g", "排骨", "鲜香菇", "菌菇", "虾仁 100g", "虾仁 80g", "鲜虾", "鲈鱼 180g", "鲈鱼", "浓肉汤"],
                replacement: "清蒸去皮鸡胸肉或嫩豆腐（弃浓汤、少嘌呤）"
            )
            if !newDetail.contains("痛风") {
                newDetail += "（痛风/高尿酸期忌老火肉汤、海鲜与高嘌呤菌菇）"
            }
        }

        if constraints.hasReflux && (timeSlot.contains("07:") || timeSlot.contains("08:") || timeSlot.contains("09:")) {
            newTitle = newTitle.replacingOccurrences(of: "生姜陈皮饮", with: "温和陈皮山药水")
            newTitle = newTitle.replacingOccurrences(of: "生姜红枣温胃饮", with: "温和山药红枣水")
            newTitle = newTitle.replacingOccurrences(of: "陈皮姜茶包", with: "温和山药陈皮茶")
            newDetail = replaceProteinTokens(
                in: newDetail,
                targets: ["老姜 2 片 + ", "老姜 1 片 + ", "独立陈皮姜茶包"],
                replacement: "干山药片 10g + 少许陈皮（餐后温服）"
            )
            if !newDetail.contains("反流") {
                newDetail += "（反流期忌空腹浓茶与姜辣刺激）"
            }
        }

        if constraints.hasHypertension && !newDetail.contains("少盐") && !newDetail.contains("低钠") {
            newDetail += "（控盐清淡烹调，避开腌制咸菜与重口汤底）"
        }

        if constraints.isPregnantOrNursing && newReasoning.contains("薏米") {
            newReasoning = "孕哺期已替换为山药陈皮温和护脾。"
        }

        return (newTitle, newDetail, newReasoning)
    }

    static func adaptPayload(
        _ payload: AIPlannedCardPayload,
        diningEnvironment: String,
        dietaryPreferences: [String],
        healthSafetyFlags: [String] = []
    ) -> AIPlannedCardPayload {
        let constraints = DietaryConstraints(preferences: dietaryPreferences, healthSafetyFlags: healthSafetyFlags)

        if payload.resolvedCategory != .diet {
            var updatedTitle = payload.title
            var updatedDetail = payload.actionDetail
            var updatedReasoning = payload.reasoning

            if payload.resolvedCategory == .fitness && (constraints.isPregnantOrNursing || constraints.isMenstrual) {
                if updatedTitle.contains("游泳") || updatedTitle.contains("抗阻") || updatedTitle.contains("深蹲") || updatedTitle.contains("壶铃") {
                    updatedTitle = constraints.isPregnantOrNursing
                        ? "温和餐后散步 + 肩颈舒展(15min)"
                        : "经期舒缓拉伸 + 腹式呼吸(15min)"
                    updatedDetail = constraints.isPregnantOrNursing
                        ? "室内或平坦路面缓步 15 分钟，配合轻柔肩颈与上肢伸展，避免深蹲跑跳与冷水游泳。"
                        : "生理期避开冷水下水与负重深蹲，改做温和骨盆放松与深长呼吸。"
                    updatedReasoning = constraints.isPregnantOrNursing
                        ? "孕哺期护胎稳气，避开高冲击与冷水。"
                        : "生理期避免冷水受寒与腹压增大。"
                }
            }

            if payload.resolvedCategory == .lifestyle {
                if constraints.isPregnantOrNursing && (updatedTitle.contains("艾草") || updatedDetail.contains("艾草")) {
                    updatedTitle = updatedTitle.replacingOccurrences(of: "艾草温水泡脚", with: "温水轻洗双足")
                    updatedDetail = updatedDetail.replacingOccurrences(of: "艾草", with: "温水")
                    updatedDetail += "（孕期泡脚水温 ≤38°C 且不超过 10 分钟，忌活血熏洗）"
                } else if (constraints.isMenstrual || constraints.hasHypertension) && updatedTitle.contains("泡脚") {
                    updatedTitle = updatedTitle.replacingOccurrences(of: "艾草温水泡脚", with: "温水轻洗双足")
                    updatedTitle = updatedTitle.replacingOccurrences(of: "40°C 温水泡脚", with: "温水轻洗双足")
                    updatedTitle = updatedTitle.replacingOccurrences(of: "温水泡脚", with: "温水轻洗双足")
                    updatedDetail = "使用 ≤38°C 温水轻洗双足 8～10 分钟即擦干（忌过烫大汗），睡前平稳深呼吸。"
                    if constraints.isMenstrual {
                        updatedReasoning = "生理期防过热活血致经量波动，温润护足即可。"
                    } else {
                        updatedReasoning = "血压管理期避免过烫久泡引起血压波动。"
                    }
                }
            }

            let defaultCore = payload.corePrinciple.isEmpty
                ? (payload.resolvedCategory == .fitness ? "护膝微汗不透支，顺应今日气候" : "温足安神，顺应夜间修复节律")
                : payload.corePrinciple
            let defaultSwap = payload.flexibleSwapHint.isEmpty
                ? (payload.resolvedCategory == .fitness ? "忙碌或累了可改成室内 15 分钟拉伸或轻缓散步。" : "太困时简化成温水轻洗后早睡即可。")
                : payload.flexibleSwapHint
            return AIPlannedCardPayload(
                category: payload.category,
                timeSlot: payload.timeSlot,
                title: updatedTitle,
                actionDetail: updatedDetail,
                reasoning: updatedReasoning,
                corePrinciple: defaultCore,
                flexibleSwapHint: defaultSwap
            )
        }

        let adapted = adaptCard(
            title: payload.title,
            detail: payload.actionDetail,
            reasoning: payload.reasoning,
            timeSlot: payload.timeSlot,
            diningEnvironment: diningEnvironment,
            dietaryPreferences: dietaryPreferences,
            healthSafetyFlags: healthSafetyFlags
        )
        let defaultCore = payload.corePrinciple.isEmpty
            ? inferDietCorePrinciple(for: payload.timeSlot)
            : payload.corePrinciple
        var defaultSwap = payload.flexibleSwapHint.isEmpty
            ? inferDietSwapHint(for: payload.timeSlot, constraints: constraints)
            : payload.flexibleSwapHint
        if constraints.avoidNuts {
            defaultSwap = defaultSwap.replacingOccurrences(of: "几颗原味坚果", with: "1 个水煮蛋")
            defaultSwap = defaultSwap.replacingOccurrences(of: "几颗坚果", with: "1 个水煮蛋")
            defaultSwap = defaultSwap.replacingOccurrences(of: "坚果", with: "无糖豆浆")
        }
        return AIPlannedCardPayload(
            category: payload.category,
            timeSlot: payload.timeSlot,
            title: adapted.title,
            actionDetail: adapted.detail,
            reasoning: adapted.reasoning,
            corePrinciple: defaultCore,
            flexibleSwapHint: defaultSwap
        )
    }

    private static func inferDietCorePrinciple(for timeSlot: String) -> String {
        if timeSlot.contains("08:") || timeSlot.contains("09:") {
            return "先垫温热谷物与蛋白，再小口喝顺时茶饮"
        }
        if timeSlot.contains("18:") || timeSlot.contains("19:") {
            return "晚餐温软、优质蛋白配绿叶菜、主食减半"
        }
        return "温热 + 优质蛋白 + 少油少甜，吃七八分饱"
    }

    private static func inferDietSwapHint(for timeSlot: String, constraints: DietaryConstraints) -> String {
        let snackOption: String
        if constraints.avoidDairy || constraints.avoidEgg {
            snackOption = constraints.avoidNuts ? "半杯温无糖豆浆" : "半杯温无糖豆浆或几颗原味坚果"
        } else if constraints.needsLowGI {
            snackOption = "1 个水煮蛋或几块蒸黄瓜番茄"
        } else if constraints.avoidNuts {
            snackOption = "半根蒸玉米或 1 个水煮蛋"
        } else {
            snackOption = "半根蒸玉米或几颗坚果"
        }

        if timeSlot.contains("08:") || timeSlot.contains("09:") {
            return "买不到可换成热豆浆/燕麦配鸡蛋；上午饿了加\(snackOption)。"
        }
        if timeSlot.contains("18:") || timeSlot.contains("19:") {
            let nightSnack = constraints.avoidEgg ? "喝半杯热无糖豆浆" : "喝半杯热无糖豆浆或吃1个蒸蛋"
            return "只是推荐示范！睡前若还饿，\(nightSnack)，别硬扛。"
        }
        return "不用死扣菜名，同类清炖/白灼蛋白配时蔬都算达标；偏离了晚上顺回来即可。"
    }

    private static func replaceProteinTokens(
        in text: String,
        targets: [String],
        replacement: String
    ) -> String {
        var result = text
        for target in targets where result.contains(target) {
            result = result.replacingOccurrences(of: target, with: replacement)
        }
        return result
    }

    /// 为饮食卡片生成「外卖/食堂」真实可搜品类词与一键复制备注，自动避开忌口与安全闸门。
    static func takeawaySuggestions(
        for card: ActionCard,
        diningEnvironment: String,
        dietaryPreferences: [String],
        healthSafetyFlags: [String]
    ) -> (keywords: [String], orderNote: String) {
        let constraints = DietaryConstraints(preferences: dietaryPreferences, healthSafetyFlags: healthSafetyFlags)
        let slot = card.timeSlot

        var keywords: [String]
        if slot.contains("07:") || slot.contains("08:") || slot.contains("09:") {
            if constraints.needsLowGI {
                keywords = ["无糖豆浆+水煮蛋", "全麦鸡胸三明治", "杂粮鸡蛋煎饼(少酱)"]
            } else if constraints.vegetarian {
                keywords = ["热无糖豆浆+杂粮包", "小米南瓜粥", "燕麦热粥"]
            } else {
                keywords = ["小米粥+水煮蛋", "瘦肉肠粉/云吞(少油)", "热豆浆+杂粮饭团"]
            }
        } else if slot.contains("18:") || slot.contains("19:") {
            if constraints.vegetarian {
                keywords = ["菌菇豆腐煲(少油)", "清汤素面(少主食)", "温热轻食豆腐碗"]
            } else if constraints.hasGout {
                keywords = ["清蒸鸡肉轻食碗", "白灼时蔬+蒸蛋", "鸡丝清汤面(弃汤)"]
            } else {
                keywords = ["清汤鸡丝蔬菜碗", "冬瓜排骨/鸡肉清汤(去油)", "温热鸡胸沙拉(熟菜)"]
            }
        } else {
            if constraints.vegetarian {
                keywords = ["麻酱拌面(少油)+烫青菜", "菌菇豆腐盖饭(半饭)", "素食热卤(微辣/免辣)"]
            } else if constraints.hasGout {
                keywords = ["去皮白切鸡饭(半饭)", "清蒸鸡胸轻食碗", "鸡蛋番茄拌面(少油)"]
            } else if constraints.avoidRedMeat {
                keywords = ["清汤鸡肉米粉", "去皮白切鸡饭", "鸡丝荞麦温面"]
            } else {
                keywords = ["潮汕牛肉粉(清汤)", "去皮白切鸡饭(半饭)", "清汤米线(多青菜)"]
            }
        }

        if constraints.avoidSeafood {
            keywords = keywords.map { $0.replacingOccurrences(of: "鱼", with: "鸡肉") }
        }

        var notes: [String] = ["少油少盐", "不要冰饮"]
        if constraints.hasReflux || constraints.avoidSpicyOrGinger {
            notes.append("免辣免葱蒜")
        } else {
            notes.append("微辣或免辣")
        }
        if constraints.needsLowGI {
            notes.append("主食减半")
        }
        if diningEnvironment == "食堂" {
            notes.append("优先清蒸白灼")
        }

        return (keywords, notes.joined(separator: "、"))
    }
}
