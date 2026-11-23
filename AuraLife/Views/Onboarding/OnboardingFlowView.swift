import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct OnboardingFlowView: View {
    @Environment(\.modelContext) private var modelContext

    let onCompleted: () -> Void

    private enum Step: Int, CaseIterable {
        case basics = 0
        case diagnosis = 1
        case permissions = 2
        case assessment = 3

        var title: String {
            switch self {
            case .basics: return "基础体征与偏好"
            case .diagnosis: return "四诊合参辨体质"
            case .permissions: return "环境与顺时感知"
            case .assessment: return "初诊医嘱总结"
            }
        }
    }

    private enum DiagnosisMode: String, CaseIterable, Identifiable {
        case adaptiveInquiry = "4+2 自适应问诊"
        case importReport = "导入体质报告"

        var id: String { rawValue }
    }

    private struct BaseInquiryQuestion: Identifiable {
        let id: String
        let question: String
        let allowsMultiple: Bool
        let exclusiveOption: String?
        let options: [String]
    }

    private let baseQuestions: [BaseInquiryQuestion] = [
        BaseInquiryQuestion(
            id: "cold_heat_sweat",
            question: "1. 平时整体更偏怕冷还是怕热？",
            allowsMultiple: false,
            exclusiveOption: nil,
            options: [
                "整体偏怕冷（手脚凉或吹风易不适）",
                "整体偏怕热（手心烦热或易出汗）",
                "上面易上火，下面却怕冷",
                "寒热适中 / 不太明显"
            ]
        ),
        BaseInquiryQuestion(
            id: "stool_urine",
            question: "2. 日常二便有哪些常见情况？",
            allowsMultiple: true,
            exclusiveOption: "成形规律（均无）",
            options: [
                "大便黏腻挂壁",
                "大便不成形",
                "偏稀水样",
                "吃凉易腹泻",
                "大便干结难解",
                "小便偏黄",
                "成形规律（均无）"
            ]
        ),
        BaseInquiryQuestion(
            id: "mouth_drink",
            question: "3. 晨起口腔与饮水有哪些偏好？",
            allowsMultiple: true,
            exclusiveOption: "清爽正常（均无）",
            options: [
                "晨起口淡粘腻",
                "喜喝温热饮",
                "口干口苦",
                "偏爱凉水",
                "口干咽燥不解渴",
                "清爽正常（均无）"
            ]
        ),
        BaseInquiryQuestion(
            id: "energy_postmeal",
            question: "4. 餐后或午后常有哪些感受？",
            allowsMultiple: true,
            exclusiveOption: "精力平稳（均无）",
            options: [
                "午后头重犯困",
                "饭后容易胀气",
                "易倦气短懒言",
                "烦躁易怒或胸闷",
                "精力平稳（均无）"
            ]
        )
    ]

    private struct MicroSymptomCategory: Identifiable {
        let id: String
        let title: String
        let symptoms: [String]
    }

    private let microSymptomCategories: [MicroSymptomCategory] = [
        MicroSymptomCategory(
            id: "throat_head",
            title: "咽喉与口面",
            symptoms: ["晨起咽喉有痰", "晨起口干口苦", "刷牙偶有干呕", "晨起眼睑浮肿"]
        ),
        MicroSymptomCategory(
            id: "limbs_sweat",
            title: "手足与出汗",
            symptoms: ["脚容易出汗", "手心烦热出汗", "手脚冰凉湿冷", "夜间睡眠盗汗"]
        ),
        MicroSymptomCategory(
            id: "belly_digestion",
            title: "胸腹与消化",
            symptoms: ["饭后容易腹胀", "受凉易腹痛便溏", "容易嗳气打嗝", "胃脘偶有隐痛"]
        ),
        MicroSymptomCategory(
            id: "energy_sleep",
            title: "睡眠与精力",
            symptoms: ["吹空调颈肩发紧", "午后头重困倦", "多梦易醒难深睡", "早起身体沉重"]
        )
    ]

    private let dietaryPresets = [
        "忌生冷冰饮", "忌寒凉海鲜", "少油腻甜食", "少辛辣刺激", "偏爱温热汤羹",
        "乳糖不耐/忌牛奶", "不吃牛羊肉", "忌香菜/葱蒜", "清淡素食倾向", "控糖低升糖"
    ]
    private let fitnessPresets = [
        "室外游泳40min", "居家轻抗阻", "八段锦导引", "讨厌传统跑步有氧",
        "餐后散步", "有健身房器械", "羽毛球/球类", "久坐办公护腰", "膝盖不适避跑跳"
    ]
    private let diningOptions = ["居家做饭", "外卖", "食堂"]

    @State private var currentStep: Step = .basics

    // Step 1
    @State private var heightCM: Double = 172.0
    @State private var weightKG: Double = 72.0
    @State private var targetWeightKG: Double = 65.0
    @State private var diningEnvironment: String = "居家做饭"
    @State private var selectedDietPrefs: [String] = ["忌生冷冰饮", "偏爱温热汤羹"]
    @State private var selectedFitnessPrefs: [String] = ["居家轻抗阻", "讨厌传统跑步有氧"]
    @State private var newDietTag: String = ""
    @State private var newFitnessTag: String = ""
    @State private var constraintNote: String = ""
    @State private var isSyncingHealthWeight: Bool = false
    @State private var healthFillMessage: String?
    @State private var healthBaseline: HealthKitBaselineTrend = .empty
    @State private var isSyncingHealthBaseline: Bool = false
    @State private var healthBaselineStatusMessage: String?

    // Step 2
    @State private var diagnosisMode: DiagnosisMode = .adaptiveInquiry
    @State private var baseAnswers: [String: [String]] = [:]
    @State private var selectedCustomSymptoms: [String] = []
    @State private var newCustomSymptom: String = ""
    @State private var followUpResponse: AIOnboardingFollowUpResponse?
    @State private var followUpAnswers: [String: String] = [:]
    @State private var isCheckingFollowUp: Bool = false
    @State private var reportText: String = ""
    @State private var selectedReportItem: PhotosPickerItem?
    @State private var isRecognizingReport: Bool = false
    @State private var tongueImage: UIImage?
    @State private var tongueQuality: TonguePhotoQuality?
    @State private var faceImage: UIImage?
    @State private var faceQuality: TonguePhotoQuality?
    @State private var activeCaptureMode: DiagnosticCaptureMode = .tongue
    @State private var isShowingTongueCapture: Bool = false
    @State private var voiceTranscript: String = ""
    @State private var voiceAcousticSummary: String?
    private var speechService = SpeechDiagnosisService.shared

    // Step 3
    @State private var city: String = "深圳"
    @State private var weatherTempC: Double = 24.0
    @State private var weatherCondition: String = "晴"
    @State private var weatherHumidity: Double = 68.0
    @State private var weatherWindKmh: Double = 9.0
    @State private var weatherSource: String = "默认初始"
    @State private var isFetchingWeather: Bool = false
    @State private var weatherStatusMessage: String?
    @State private var notificationEnabled: Bool = false
    @State private var notificationStatusMessage: String?
    @State private var isShowingAISettings: Bool = false
    @State private var isAILiveConfigured: Bool = AIConfiguration.load().hasValidKey

    // Step 4
    @State private var isGeneratingAssessment: Bool = false
    @State private var streamingStatus: String?
    @State private var assessmentResult: (response: AIOnboardingConstitutionResponse, source: AIServiceSource)?
    @State private var assessmentError: String?

    private var allBaseAnswered: Bool {
        baseQuestions.allSatisfy { !(baseAnswers[$0.id]?.isEmpty ?? true) }
    }

    private var allFollowUpAnswered: Bool {
        guard let followUpResponse, followUpResponse.needFollowUp else { return true }
        return followUpResponse.questions.allSatisfy { followUpAnswers[$0.id] != nil }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                stepProgressHeader

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch currentStep {
                        case .basics:
                            stepBasicsContent
                        case .diagnosis:
                            stepDiagnosisContent
                        case .permissions:
                            stepPermissionsContent
                        case .assessment:
                            stepAssessmentContent
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 24)
                }
            }
            .background(AuraTheme.canvasBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if currentStep != .basics {
                        Button("上一步") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                currentStep = Step(rawValue: currentStep.rawValue - 1) ?? .basics
                            }
                        }
                        .foregroundStyle(AuraTheme.secondaryText)
                        .disabled(isCheckingFollowUp || isGeneratingAssessment)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("示例体验") {
                        enterWithDemoProfile()
                    }
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.secondaryText)
                    .disabled(isGeneratingAssessment)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
            .sheet(isPresented: $isShowingTongueCapture) {
                TongueCaptureSheet(mode: activeCaptureMode) { image, quality in
                    switch activeCaptureMode {
                    case .tongue:
                        tongueImage = image
                        tongueQuality = quality
                    case .face:
                        faceImage = image
                        faceQuality = quality
                    }
                }
            }
            .sheet(isPresented: $isShowingAISettings) {
                AISettingsSheet {
                    isAILiveConfigured = AIConfiguration.load().hasValidKey
                }
            }
            .onChange(of: selectedReportItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await recognizeReportPhoto(newItem)
                }
            }
        }
    }

    // MARK: - Header

    private var stepProgressHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("AuraLife · 顺时建档")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuraTheme.sageGreen)

                Spacer()

                Text("第 \(currentStep.rawValue + 1)/\(Step.allCases.count) 步 · \(currentStep.title)")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            HStack(spacing: 6) {
                ForEach(Step.allCases, id: \.rawValue) { step in
                    Capsule()
                        .fill(step.rawValue <= currentStep.rawValue ? AuraTheme.sageGreen : AuraTheme.hairline)
                        .frame(height: 4)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(AuraTheme.canvasBackground)
    }

    // MARK: - Step 1: Basics

    private var stepBasicsContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("先认识你的身体与生活习惯")
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("不需要背卡路里公式，只需 30 秒告诉我们你的体征与忌口。")
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("基础体征与目标")
                        .font(.headline)
                        .foregroundStyle(AuraTheme.primaryText)
                    Spacer()
                    Button {
                        Task {
                            await syncHealthBaselineInOnboarding(preferWeightPrefill: true)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if isSyncingHealthWeight {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "heart.fill")
                                    .font(.caption2)
                            }
                            Text(healthBaseline.hasMeaningfulData ? "已同步健康基线" : "读取健康基线")
                                .font(.caption.weight(.medium))
                        }
                        .foregroundStyle(AuraTheme.inkSlate)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(AuraTheme.inkSlate.opacity(0.12), in: Capsule())
                    }
                    .disabled(isSyncingHealthWeight)
                }

                HStack(spacing: 10) {
                    metricInput(title: "身高 (cm)", value: $heightCM)
                    metricInput(title: "体重 (kg)", value: $weightKG)
                    metricInput(title: "目标 (kg)", value: $targetWeightKG)
                }

                if let healthFillMessage {
                    Text(healthFillMessage)
                        .font(.caption)
                        .foregroundStyle(AuraTheme.sageGreen)
                }

                if healthBaseline.hasMeaningfulData {
                    onboardingHealthBaselineCard(compact: true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("日常就餐场景")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.secondaryText)
                    Picker("就餐场景", selection: $diningEnvironment) {
                        ForEach(diningOptions, id: \.self) { option in
                            Text(option).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .padding(16)
            .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                Text("饮食忌口与运动习惯（可多选或自定义）")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)

                Text("饮食忌口 / 偏好")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                SelectableChipsWrap(
                    presets: dietaryPresets,
                    selected: $selectedDietPrefs,
                    tint: AuraTheme.sageGreen
                )

                HStack(spacing: 8) {
                    TextField("自定义忌口或过敏原（如：对花生过敏）", text: $newDietTag)
                        .font(.subheadline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .submitLabel(.done)
                        .onSubmit { addCustomDietTag() }

                    Button("添加") {
                        addCustomDietTag()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AuraTheme.sageGreen)
                    .disabled(newDietTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Divider()

                Text("运动偏好与身体限制")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                SelectableChipsWrap(
                    presets: fitnessPresets,
                    selected: $selectedFitnessPrefs,
                    tint: AuraTheme.warmGinger
                )

                HStack(spacing: 8) {
                    TextField("自定义运动习惯或旧伤（如：腰间盘突出）", text: $newFitnessTag)
                        .font(.subheadline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .submitLabel(.done)
                        .onSubmit { addCustomFitnessTag() }

                    Button("添加") {
                        addCustomFitnessTag()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AuraTheme.warmGinger)
                    .disabled(newFitnessTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("补充说明（可选）")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.secondaryText)
                    TextField("例如：家里只有一对 5kg 哑铃，或正在备孕/服药等", text: $constraintNote, axis: .vertical)
                        .font(.subheadline)
                        .lineLimit(1...3)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            .padding(16)
            .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
        }
    }

    private func metricInput(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AuraTheme.secondaryText)
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Step 2: 4+2 Adaptive Inquiry & Tongue Capture

    private var stepDiagnosisContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("中医四诊合参建档")
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("无现成报告时，通过「十问歌 4+2 自适应问诊」与自然光舌象联合判别，准确率更高。")
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Picker("采集方式", selection: $diagnosisMode) {
                ForEach(DiagnosisMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if diagnosisMode == .adaptiveInquiry {
                VStack(spacing: 12) {
                    ForEach(baseQuestions) { item in
                        baseInquiryQuestionCard(item)
                    }
                }

                microSymptomSupplementCard

                if let followUpResponse, followUpResponse.needFollowUp {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "stethoscope")
                                .foregroundStyle(AuraTheme.warmGinger)
                            Text("第 2 层精准排疑追问")
                                .font(.headline)
                                .foregroundStyle(AuraTheme.primaryText)
                        }

                        Text(followUpResponse.reasoningHint)
                            .font(.caption)
                            .foregroundStyle(AuraTheme.secondaryText)

                        ForEach(followUpResponse.questions) { q in
                            inquiryQuestionCard(
                                question: q.question,
                                options: q.options,
                                selection: Binding(
                                    get: { followUpAnswers[q.id] },
                                    set: { followUpAnswers[q.id] = $0 }
                                )
                            )
                        }
                    }
                    .padding(14)
                    .background(AuraTheme.warmGinger.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AuraTheme.warmGinger.opacity(0.32), lineWidth: 1)
                    )
                }
            } else {
                reportImportCard
                microSymptomSupplementCard
            }

            voiceInquiryCard
            tongueCaptureCard
            faceCaptureCard
        }
    }

    private func baseInquiryQuestionCard(_ item: BaseInquiryQuestion) -> some View {
        let selectedItems = baseAnswers[item.id] ?? []

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text(item.question)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text(item.allowsMultiple ? "可多选" : "单选")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(item.allowsMultiple ? AuraTheme.sageGreen : AuraTheme.inkSlate)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        (item.allowsMultiple ? AuraTheme.sageGreen : AuraTheme.inkSlate).opacity(0.12),
                        in: Capsule()
                    )
            }

            if item.allowsMultiple {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(item.options, id: \.self) { option in
                        let isSelected = selectedItems.contains(option)
                        Button {
                            toggleBaseMultiOption(option, for: item)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                Text(option)
                                    .font(.caption.weight(.medium))
                            }
                            .foregroundStyle(isSelected ? .white : AuraTheme.primaryText)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? AuraTheme.sageGreen : AuraTheme.subtleSurface.opacity(0.85),
                                in: Capsule()
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                VStack(spacing: 7) {
                    ForEach(item.options, id: \.self) { option in
                        let isSelected = selectedItems.contains(option)
                        Button {
                            HapticFeedback.impact(.light)
                            withAnimation(.easeInOut(duration: 0.16)) {
                                baseAnswers[item.id] = [option]
                                followUpResponse = nil
                                followUpAnswers.removeAll()
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? AuraTheme.sageGreen : AuraTheme.secondaryText.opacity(0.5))
                                Text(option)
                                    .font(.subheadline)
                                    .foregroundStyle(AuraTheme.primaryText)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                isSelected ? AuraTheme.sageGreen.opacity(0.12) : AuraTheme.subtleSurface.opacity(0.8),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(isSelected ? AuraTheme.sageGreen.opacity(0.55) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private func toggleBaseMultiOption(_ option: String, for item: BaseInquiryQuestion) {
        HapticFeedback.impact(.light)
        withAnimation(.easeInOut(duration: 0.16)) {
            var current = baseAnswers[item.id] ?? []
            if let exclusive = item.exclusiveOption {
                if option == exclusive {
                    current = current.contains(exclusive) ? [] : [exclusive]
                } else {
                    current.removeAll { $0 == exclusive }
                    if current.contains(option) {
                        current.removeAll { $0 == option }
                    } else {
                        current.append(option)
                    }
                }
            } else {
                if current.contains(option) {
                    current.removeAll { $0 == option }
                } else {
                    current.append(option)
                }
            }
            baseAnswers[item.id] = current
            followUpResponse = nil
            followUpAnswers.removeAll()
        }
    }

    private func inquiryQuestionCard(
        question: String,
        options: [String],
        selection: Binding<String?>
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AuraTheme.primaryText)

            VStack(spacing: 7) {
                ForEach(options, id: \.self) { option in
                    let isSelected = selection.wrappedValue == option
                    Button {
                        HapticFeedback.impact(.light)
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selection.wrappedValue = option
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? AuraTheme.sageGreen : AuraTheme.secondaryText.opacity(0.5))
                            Text(option)
                                .font(.subheadline)
                                .foregroundStyle(AuraTheme.primaryText)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            isSelected ? AuraTheme.sageGreen.opacity(0.12) : AuraTheme.subtleSurface.opacity(0.8),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(isSelected ? AuraTheme.sageGreen.opacity(0.55) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private var microSymptomSupplementCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("细微体感与身体兼症补充（选填）", systemImage: "sparkle.magnifyingglass")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                if !selectedCustomSymptoms.isEmpty {
                    Text("已纳入 \(selectedCustomSymptoms.count) 项")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AuraTheme.sageGreen)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AuraTheme.sageGreen.opacity(0.14), in: Capsule())
                }
            }

            Text("中医讲「见微知著」。若有晨起有痰、脚心出汗、吹风易受凉等具体细节，点选或输入后系统将做脏腑归类，并在第 2 层排疑追问与定制茶饮中重点关照。")
                .font(.caption)
                .foregroundStyle(AuraTheme.secondaryText)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(microSymptomCategories) { category in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(category.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                        FlowLayout(spacing: 8, lineSpacing: 8) {
                            ForEach(category.symptoms, id: \.self) { symptom in
                                let isSelected = selectedCustomSymptoms.contains(symptom)
                                Button {
                                    toggleCustomSymptom(symptom)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                                            .font(.caption2)
                                        Text(symptom)
                                            .font(.caption.weight(.medium))
                                    }
                                    .foregroundStyle(isSelected ? .white : AuraTheme.primaryText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        isSelected ? AuraTheme.sageGreen : AuraTheme.subtleSurface,
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("自定义添加（如：冬天脚汗发凉、后背怕风）", text: $newCustomSymptom)
                    .font(.subheadline)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .submitLabel(.done)
                    .onSubmit { addCustomSymptom() }

                Button("添加") {
                    addCustomSymptom()
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AuraTheme.sageGreen)
                .disabled(newCustomSymptom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if !selectedCustomSymptoms.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("已选兼症线索（点击可移除）：")
                        .font(.caption2)
                        .foregroundStyle(AuraTheme.secondaryText)

                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(selectedCustomSymptoms, id: \.self) { symptom in
                            Button {
                                removeCustomSymptom(symptom)
                            } label: {
                                HStack(spacing: 4) {
                                    Text(symptom)
                                        .font(.caption2.weight(.medium))
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .foregroundStyle(AuraTheme.warmGinger)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AuraTheme.warmGinger.opacity(0.13), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private func toggleCustomSymptom(_ symptom: String) {
        HapticFeedback.impact(.light)
        withAnimation(.easeInOut(duration: 0.16)) {
            if let index = selectedCustomSymptoms.firstIndex(of: symptom) {
                selectedCustomSymptoms.remove(at: index)
            } else {
                selectedCustomSymptoms.append(symptom)
            }
            followUpResponse = nil
            followUpAnswers.removeAll()
        }
    }

    private func addCustomSymptom() {
        let trimmed = newCustomSymptom.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        HapticFeedback.impact(.light)
        withAnimation(.easeInOut(duration: 0.16)) {
            if !selectedCustomSymptoms.contains(trimmed) {
                selectedCustomSymptoms.append(trimmed)
            }
            newCustomSymptom = ""
            followUpResponse = nil
            followUpAnswers.removeAll()
        }
    }

    private func removeCustomSymptom(_ symptom: String) {
        HapticFeedback.impact(.light)
        withAnimation(.easeInOut(duration: 0.16)) {
            selectedCustomSymptoms.removeAll { $0 == symptom }
            followUpResponse = nil
            followUpAnswers.removeAll()
        }
    }

    private var reportImportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("粘贴或截图识别第三方报告", systemImage: "doc.text.viewfinder")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)
                Spacer()
                let recognizing = isRecognizingReport
                PhotosPicker(selection: $selectedReportItem, matching: .images) {
                    Label(recognizing ? "识别中…" : "截图识别", systemImage: "photo")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AuraTheme.sageGreen)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AuraTheme.sageGreen.opacity(0.14), in: Capsule())
                }
                .disabled(recognizing)
            }

            TextEditor(text: $reportText)
                .font(.subheadline)
                .frame(minHeight: 100)
                .padding(8)
                .scrollContentBackground(.hidden)
                .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if reportText.isEmpty {
                        Text("粘贴中医体质问卷或体检摘要（如：痰湿质78分，轻微气虚，肠胃敏感）")
                            .font(.caption)
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.65))
                            .padding(14)
                            .allowsHitTesting(false)
                    }
                }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private var tongueCaptureCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("望诊加分项：自然光舌象", systemImage: "mouth")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text(tongueImage == nil ? "可选 · +14%置信度" : "已采集")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tongueImage == nil ? AuraTheme.warmGinger : AuraTheme.sageGreen)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((tongueImage == nil ? AuraTheme.warmGinger : AuraTheme.sageGreen).opacity(0.14), in: Capsule())
            }

            if let tongueImage {
                HStack(spacing: 12) {
                    Image(uiImage: tongueImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(tongueQuality?.statusText ?? "舌象照片已就绪")
                            .font(.caption)
                            .foregroundStyle(AuraTheme.primaryText)
                            .lineLimit(2)

                        HStack(spacing: 10) {
                            Button("重拍 / 更换") {
                                activeCaptureMode = .tongue
                                isShowingTongueCapture = true
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuraTheme.sageGreen)

                            Button("移除") {
                                self.tongueImage = nil
                                self.tongueQuality = nil
                            }
                            .font(.caption)
                            .foregroundStyle(AuraTheme.secondaryText)
                        }
                    }
                }
            } else {
                Text("系统将引导你在自然白光下拍摄无美颜舌象，减少暖光导致的寒热误判。")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                Button {
                    activeCaptureMode = .tongue
                    isShowingTongueCapture = true
                } label: {
                    Label("拍摄 / 上传标准化舌象", systemImage: "camera.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.sageGreen)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AuraTheme.sageGreen.opacity(0.13), in: Capsule())
                }
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private var voiceInquiryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("闻诊加分项：语音口述近况", systemImage: "waveform.and.mic")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text(voiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "可选 · +6%置信度" : "已记录")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(voiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AuraTheme.warmGinger : AuraTheme.sageGreen)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((voiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AuraTheme.warmGinger : AuraTheme.sageGreen).opacity(0.14), in: Capsule())
            }

            Text("懒得打字时，可直接口述 10～15 秒（如“最近下午老发困、吹空调腰发紧”），系统会同步分析声息强弱与症状线索。")
                .font(.caption)
                .foregroundStyle(AuraTheme.secondaryText)

            SpeechRecordingIndicator()

            if !voiceTranscript.isEmpty {
                TextField("语音转写内容（可直接微调修改）", text: $voiceTranscript, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(2...5)
                    .padding(10)
                    .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if let summary = voiceAcousticSummary, !summary.isEmpty {
                Text(summary)
                    .font(.caption2)
                    .foregroundStyle(AuraTheme.inkSlate)
            }

            if let hint = speechService.statusHint, !hint.isEmpty {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(AuraTheme.sageGreen)
            }

            if let err = speechService.errorMessage {
                Text(err)
                    .font(.caption2)
                    .foregroundStyle(.red)
            }

            HStack(spacing: 10) {
                Button {
                    Task {
                        await speechService.toggleRecording { liveText in
                            voiceTranscript = liveText
                        }
                        if !speechService.isRecording {
                            voiceAcousticSummary = speechService.acousticSummary
                        }
                    }
                } label: {
                    Label(
                        speechService.actionButtonTitle,
                        systemImage: speechService.actionSystemImage
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(speechService.isRecording ? Color.red.opacity(0.85) : AuraTheme.inkSlate, in: Capsule())
                }
                .disabled(speechService.isActionBusy)
                .opacity(speechService.isActionBusy ? 0.7 : 1)

                if !voiceTranscript.isEmpty && !speechService.isRecording {
                    Button("清空") {
                        voiceTranscript = ""
                        voiceAcousticSummary = nil
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(AuraTheme.subtleSurface, in: Capsule())
                }
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private var faceCaptureCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("望诊加分项：自然光素颜面色", systemImage: "face.smiling")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text(faceImage == nil ? "可选 · +8%置信度" : "已采集")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(faceImage == nil ? AuraTheme.warmGinger : AuraTheme.sageGreen)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((faceImage == nil ? AuraTheme.warmGinger : AuraTheme.sageGreen).opacity(0.14), in: Capsule())
            }

            if let faceImage {
                HStack(spacing: 12) {
                    Image(uiImage: faceImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(faceQuality?.statusText ?? "面色照片已就绪")
                            .font(.caption)
                            .foregroundStyle(AuraTheme.primaryText)
                            .lineLimit(2)

                        HStack(spacing: 10) {
                            Button("重拍 / 更换") {
                                activeCaptureMode = .face
                                isShowingTongueCapture = true
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuraTheme.sageGreen)

                            Button("移除") {
                                self.faceImage = nil
                                self.faceQuality = nil
                            }
                            .font(.caption)
                            .foregroundStyle(AuraTheme.secondaryText)
                        }
                    }
                }
            } else {
                Text("素颜自然白光下辅助观察面色光泽、浮肿或两颧潮红倾向（如带妆可跳过）。")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                Button {
                    activeCaptureMode = .face
                    isShowingTongueCapture = true
                } label: {
                    Label("拍摄 / 上传自然光素颜面色", systemImage: "person.crop.circle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.inkSlate)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AuraTheme.inkSlate.opacity(0.13), in: Capsule())
                }
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    // MARK: - Step 3: Permissions & Context

    private var stepPermissionsContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("开启顺时环境与温柔提醒")
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("本地气候与节气会参与辨证（排除外湿误判），所有权限均可按需跳过。")
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("本地城市与实时气象", systemImage: "location.fill")
                        .font(.headline)
                        .foregroundStyle(AuraTheme.primaryText)
                    Spacer()
                    Text("\(city) · \(Int(weatherTempC.rounded()))°C \(weatherCondition)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AuraTheme.sageGreen)
                }

                Text("用于结合温湿度、风速与二十四节气调整户外运动及祛湿强度。")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                Button {
                    Task {
                        await fetchWeatherInOnboarding()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isFetchingWeather {
                            ProgressView().controlSize(.mini).tint(.white)
                        } else {
                            Image(systemName: "sun.max.fill")
                        }
                        Text(isFetchingWeather ? "正在获取定位天气…" : "授权定位并同步当前城市天气")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(AuraTheme.sageGreen, in: Capsule())
                }
                .disabled(isFetchingWeather)

                if let weatherStatusMessage {
                    Text(weatherStatusMessage)
                        .font(.caption)
                        .foregroundStyle(AuraTheme.sageGreen)
                }
            }
            .padding(16)
            .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("14 天 HealthKit 生理基线", systemImage: "heart.text.square.fill")
                        .font(.headline)
                        .foregroundStyle(AuraTheme.primaryText)
                    Spacer()
                    Text(healthBaseline.hasMeaningfulData ? "已就绪" : "可选")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(healthBaseline.hasMeaningfulData ? AuraTheme.sageGreen : AuraTheme.secondaryText)
                }

                Text("读取近两周静息心率、HRV、睡眠规律、腕温与经期趋势，用于交叉验证寒热虚实（不作单独诊断）。")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                Button {
                    Task {
                        await syncHealthBaselineInOnboarding(preferWeightPrefill: false)
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isSyncingHealthBaseline {
                            ProgressView().controlSize(.mini).tint(.white)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(isSyncingHealthBaseline ? "正在同步 14 天基线…" : (healthBaseline.hasMeaningfulData ? "重新同步生理基线" : "授权并同步 14 天生理基线"))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(AuraTheme.inkSlate, in: Capsule())
                }
                .disabled(isSyncingHealthBaseline)

                if healthBaseline.hasMeaningfulData {
                    onboardingHealthBaselineCard(compact: false)
                }

                if let healthBaselineStatusMessage {
                    Text(healthBaselineStatusMessage)
                        .font(.caption)
                        .foregroundStyle(AuraTheme.sageGreen)
                }
            }
            .padding(16)
            .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("关键时段温和提醒", systemImage: "bell.badge.fill")
                        .font(.headline)
                        .foregroundStyle(AuraTheme.primaryText)
                    Spacer()
                    Text(notificationEnabled ? "已开启" : "未开启")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(notificationEnabled ? AuraTheme.sageGreen : AuraTheme.secondaryText)
                }

                Text("仅在喝茶饮、运动窗口、睡前控水等节点轻提醒，卡片完成后自动撤销。")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.secondaryText)

                Button {
                    Task {
                        await enableNotificationsInOnboarding()
                    }
                } label: {
                    Text(notificationEnabled ? "已允许温和提醒" : "允许发送温和顺时提醒")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(notificationEnabled ? AuraTheme.sageGreen : AuraTheme.primaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            notificationEnabled ? AuraTheme.sageGreen.opacity(0.13) : AuraTheme.subtleSurface,
                            in: Capsule()
                        )
                }

                if let notificationStatusMessage {
                    Text(notificationStatusMessage)
                        .font(.caption)
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            }
            .padding(16)
            .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))

            Button {
                isShowingAISettings = true
            } label: {
                HStack {
                    Image(systemName: isAILiveConfigured ? "sparkles" : "cpu")
                        .foregroundStyle(isAILiveConfigured ? AuraTheme.sageGreen : AuraTheme.warmGinger)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isAILiveConfigured ? "AI 引擎：已配置云端模型" : "AI 引擎：内置离线演示引擎（可点击配置 Key）")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AuraTheme.primaryText)
                        Text("未填 Key 也可直接完成建档与全流程体验")
                            .font(.caption2)
                            .foregroundStyle(AuraTheme.secondaryText)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.secondaryText)
                }
                .padding(14)
                .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Step 4: Assessment Result

    private var stepAssessmentContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isGeneratingAssessment {
                VStack(spacing: 14) {
                    ProgressView()
                        .controlSize(.large)
                        .tint(AuraTheme.sageGreen)

                    Text(streamingStatus ?? "正在四诊合参并生成第 1 份顺时方案…")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AuraTheme.primaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(32)
                .frame(maxWidth: .infinity)
                .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
            } else if let result = assessmentResult {
                let res = result.response
                let stage = res.suggestedPhaseSpec.resolvedStageKind
                let boundary = res.suggestedPhaseSpec.dietaryBoundary

                VStack(alignment: .leading, spacing: 6) {
                    Text("初诊医嘱总结")
                        .font(.system(.title2, design: .serif, weight: .semibold))
                        .foregroundStyle(AuraTheme.primaryText)

                    Text("先摸清身体现在的卡点、调理方向与预期周期，再看每天吃练什么会更从容。")
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.secondaryText)
                }

                // 1. 体质倾向与置信度
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("初诊体质倾向")
                            .font(.headline)
                            .foregroundStyle(AuraTheme.primaryText)

                        Spacer()

                        Text("置信度 \(res.clampedConfidence)%")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(res.clampedConfidence >= 80 ? AuraTheme.sageGreen : AuraTheme.warmGinger)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background((res.clampedConfidence >= 80 ? AuraTheme.sageGreen : AuraTheme.warmGinger).opacity(0.14), in: Capsule())
                    }

                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(res.allConstitutionTags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuraTheme.warmGinger)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(AuraTheme.warmGinger.opacity(0.13), in: Capsule())
                        }
                    }

                    if !selectedCustomSymptoms.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("已结合考量的兼症细节：")
                                .font(.caption2)
                                .foregroundStyle(AuraTheme.secondaryText)
                            FlowLayout(spacing: 6, lineSpacing: 6) {
                                ForEach(selectedCustomSymptoms, id: \.self) { sym in
                                    Text(sym)
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(AuraTheme.sageGreen)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(AuraTheme.sageGreen.opacity(0.12), in: Capsule())
                                }
                            }
                        }
                    }

                    if res.needsThreeDayTrial {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                .foregroundStyle(AuraTheme.warmGinger)
                            Text("已开启「前 3 天以方测证试探校准」：先温和试探观察 2 天，复诊反馈后系统会自动纠偏并将置信度提至 82%+。")
                                .font(.caption)
                                .foregroundStyle(AuraTheme.primaryText)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AuraTheme.warmGinger.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(16)
                .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(stage.accentColor.opacity(0.35), lineWidth: 1))

                // 2. 当前主要问题是什么
                consultAdvisoryCard(
                    icon: "stethoscope",
                    tint: AuraTheme.warmGinger,
                    title: "1. 你现在主要卡在什么问题？",
                    bodyText: res.plainDiagnosis,
                    footerBadge: "依据：\(res.clinicalSummary)"
                )

                // 3. 整体调整思路与分期
                consultAdvisoryCard(
                    icon: "arrow.triangle.branch",
                    tint: stage.accentColor,
                    title: "2. 接下来的整体调整思路",
                    bodyText: res.strategyOverview,
                    footerBadge: "第 1 步：\(res.suggestedPhaseSpec.phaseName)（\(res.suggestedPhaseSpec.therapeuticPrinciple)）\n之后衔接：\(res.suggestedPhaseSpec.nextStageHint)"
                )

                // 4. 大概需要多久 & 怎么看效果
                consultAdvisoryCard(
                    icon: "calendar.badge.clock",
                    tint: AuraTheme.inkSlate,
                    title: "3. 大概需要多久、怎么看有效？",
                    bodyText: res.expectedTimeline,
                    footerBadge: "本阶段预计 \(res.suggestedPhaseSpec.normalizedPlannedDays) 天 · 转段信号：\(res.suggestedPhaseSpec.exitCriteria)"
                )

                // 5. 饮食红绿灯边界（防焦虑）
                VStack(alignment: .leading, spacing: 12) {
                    Label("4. 饮食红绿灯（不必死守推荐菜单）", systemImage: "leaf.circle.fill")
                        .font(.headline)
                        .foregroundStyle(AuraTheme.primaryText)

                    Text(boundary.flexibilityNote)
                        .font(.caption)
                        .foregroundStyle(AuraTheme.primaryText)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AuraTheme.sageGreen.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 8) {
                        boundaryRow(label: "绿灯 · 放心吃 / 饿了可加餐", items: boundary.greenLightFoods, tint: AuraTheme.sageGreen)
                        boundaryRow(label: "黄灯 · 适量减半", items: boundary.yellowLightLimit, tint: AuraTheme.warmGinger)
                        boundaryRow(label: "红灯 · 本阶段尽量避开", items: boundary.redLightAvoid, tint: .red.opacity(0.82))
                    }
                }
                .padding(16)
                .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
            } else if let assessmentError {
                VStack(alignment: .leading, spacing: 10) {
                    Text("生成初诊方案时遇到问题：\(assessmentError)")
                        .font(.subheadline)
                        .foregroundStyle(.red)

                    Button("重试生成") {
                        Task {
                            await runFinalAssessment()
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AuraTheme.sageGreen)
                }
                .padding(16)
                .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: - Bottom Action Bar

    private var bottomActionBar: some View {
        Button {
            Task {
                await handlePrimaryAction()
            }
        } label: {
            HStack(spacing: 8) {
                if isCheckingFollowUp || isGeneratingAssessment {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                }
                Text(primaryButtonTitle)
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(isPrimaryEnabled ? AuraTheme.sageGreen : AuraTheme.secondaryText.opacity(0.35), in: Capsule())
        }
        .disabled(!isPrimaryEnabled || isCheckingFollowUp || isGeneratingAssessment)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(AuraTheme.canvasBackground.opacity(0.96))
    }

    private var primaryButtonTitle: String {
        switch currentStep {
        case .basics:
            return "下一步：开始四诊辨体质"
        case .diagnosis:
            if isCheckingFollowUp {
                return "正在分析十问歌线索…"
            }
            if diagnosisMode == .adaptiveInquiry && followUpResponse == nil {
                return "校验并进入下一步"
            }
            return "下一步：环境与提醒设置"
        case .permissions:
            return "生成我的第 1 份顺时方案"
        case .assessment:
            return isGeneratingAssessment ? "正在整理初诊医嘱…" : "明白思路，看今日具体安排"
        }
    }

    private var isPrimaryEnabled: Bool {
        switch currentStep {
        case .basics:
            return heightCM > 80 && weightKG > 25 && targetWeightKG > 25
        case .diagnosis:
            if diagnosisMode == .adaptiveInquiry {
                return allBaseAnswered && allFollowUpAnswered
            }
            return !reportText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || tongueImage != nil
                || faceImage != nil
                || !voiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .permissions:
            return true
        case .assessment:
            return assessmentResult != nil
        }
    }

    // MARK: - Actions

    private func handlePrimaryAction() async {
        switch currentStep {
        case .basics:
            withAnimation(.easeInOut(duration: 0.22)) {
                currentStep = .diagnosis
            }

        case .diagnosis:
            if speechService.isRecording {
                await speechService.stopRecordingAndWait()
                voiceAcousticSummary = speechService.acousticSummary
            }
            if diagnosisMode == .adaptiveInquiry && followUpResponse == nil {
                isCheckingFollowUp = true
                defer { isCheckingFollowUp = false }
                let orderedBase = orderedBaseAnswers()
                do {
                    let result = try await AIService.shared.generateAdaptiveOnboardingFollowUp(
                        heightCM: heightCM,
                        weightKG: weightKG,
                        targetWeightKG: targetWeightKG,
                        baseAnswers: orderedBase,
                        customSymptoms: selectedCustomSymptoms,
                        voiceTranscript: voiceTranscript,
                        acousticSummary: voiceAcousticSummary ?? speechService.acousticSummary,
                        reportText: reportText,
                        hasTongueImage: tongueImage != nil,
                        hasFaceImage: faceImage != nil,
                        city: city,
                        weatherTempC: weatherTempC,
                        weatherCondition: weatherCondition,
                        healthBaselineSummary: healthBaseline.hasMeaningfulData ? healthBaseline.promptLine : ""
                    )
                    if result.payload.needFollowUp && !result.payload.questions.isEmpty {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                            followUpResponse = result.payload
                        }
                        return
                    }
                } catch {
                    // 追问生成异常时平滑进入下一步
                    AILog.warning("Onboarding", "追问阶段异常，跳过追加问题: \(error.localizedDescription)")
                }
            }
            withAnimation(.easeInOut(duration: 0.22)) {
                currentStep = .permissions
            }

        case .permissions:
            withAnimation(.easeInOut(duration: 0.22)) {
                currentStep = .assessment
            }
            await runFinalAssessment()

        case .assessment:
            if let result = assessmentResult {
                persistOnboardingResult(result.response, source: result.source)
                HapticFeedback.notify(.success)
                onCompleted()
            }
        }
    }

    private func orderedBaseAnswers() -> [OnboardingInquiryAnswer] {
        baseQuestions.compactMap { q in
            guard let selections = baseAnswers[q.id], !selections.isEmpty else { return nil }
            return OnboardingInquiryAnswer(
                id: q.id,
                question: q.question,
                answer: selections.joined(separator: "、")
            )
        }
    }

    private func addCustomDietTag() {
        let trimmed = newDietTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !selectedDietPrefs.contains(trimmed) {
            HapticFeedback.impact(.light)
            selectedDietPrefs.append(trimmed)
        }
        newDietTag = ""
    }

    private func addCustomFitnessTag() {
        let trimmed = newFitnessTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !selectedFitnessPrefs.contains(trimmed) {
            HapticFeedback.impact(.light)
            selectedFitnessPrefs.append(trimmed)
        }
        newFitnessTag = ""
    }

    private func orderedAllAnswers() -> [OnboardingInquiryAnswer] {
        var all = orderedBaseAnswers()
        if let followUpQuestions = followUpResponse?.questions {
            for q in followUpQuestions {
                if let ans = followUpAnswers[q.id] {
                    all.append(OnboardingInquiryAnswer(id: q.id, question: q.question, answer: ans))
                }
            }
        }
        if !selectedCustomSymptoms.isEmpty {
            all.append(OnboardingInquiryAnswer(
                id: "custom_micro_symptoms",
                question: "自诉兼症与细微体征",
                answer: selectedCustomSymptoms.joined(separator: "、")
            ))
        }
        let trimmedNote = constraintNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty {
            all.append(OnboardingInquiryAnswer(id: "extra_constraint", question: "个人特殊限制与设备补充", answer: trimmedNote))
        }
        return all
    }

    private func runFinalAssessment() async {
        isGeneratingAssessment = true
        assessmentError = nil
        streamingStatus = "正在综合四诊线索…"
        defer {
            isGeneratingAssessment = false
            streamingStatus = nil
        }

        do {
            let result = try await AIService.shared.evaluateOnboardingConstitution(
                heightCM: heightCM,
                weightKG: weightKG,
                targetWeightKG: targetWeightKG,
                diningEnvironment: diningEnvironment,
                dietaryPreferences: selectedDietPrefs,
                fitnessPreferences: selectedFitnessPrefs,
                customSymptoms: selectedCustomSymptoms,
                allAnswers: orderedAllAnswers(),
                voiceTranscript: voiceTranscript,
                acousticSummary: voiceAcousticSummary ?? speechService.acousticSummary,
                reportText: reportText,
                tongueImage: tongueImage,
                faceImage: faceImage,
                city: city,
                weatherTempC: weatherTempC,
                weatherCondition: weatherCondition,
                weatherHumidity: weatherHumidity,
                healthBaselineSummary: healthBaseline.hasMeaningfulData ? healthBaseline.promptLine : "",
                onStreamProgress: { progress in
                    Task { @MainActor in
                        streamingStatus = progress
                    }
                }
            )
            withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                assessmentResult = (result.payload, result.source)
            }
        } catch {
            assessmentError = error.localizedDescription
        }
    }

    private func persistOnboardingResult(_ response: AIOnboardingConstitutionResponse, source: AIServiceSource) {
        clearExistingUserDataForRebuild()

        let methodParts: [String] = [
            diagnosisMode == .adaptiveInquiry ? "4+2辨证" : "报告导入",
            !voiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "语音" : nil,
            tongueImage != nil ? "舌象" : nil,
            faceImage != nil ? "面色" : nil,
            healthBaseline.hasMeaningfulData ? "14天体征基线" : nil
        ].compactMap { $0 }

        let trimmedNote = constraintNote.trimmingCharacters(in: .whitespacesAndNewlines)
        var initialTolerance = [response.baselineToleranceNote]
        if !trimmedNote.isEmpty && !initialTolerance.contains(trimmedNote) {
            initialTolerance.append("个人限制：\(trimmedNote)")
        }

        let profile = UserConstitutionProfile(
            heightCM: heightCM,
            weightKG: weightKG,
            targetWeightKG: targetWeightKG,
            constitutionTags: response.allConstitutionTags,
            customSymptoms: selectedCustomSymptoms,
            dietaryPreferences: selectedDietPrefs,
            fitnessPreferences: selectedFitnessPrefs,
            toleranceNotes: initialTolerance,
            constitutionConfidencePercent: response.clampedConfidence,
            assessmentMethod: methodParts.joined(separator: " + "),
            needsCalibrationTrial: response.needsThreeDayTrial,
            diningEnvironment: diningEnvironment,
            rawReportSummary: reportText.isEmpty ? response.clinicalSummary : reportText
        )
        modelContext.insert(profile)

        let phaseSpec = response.suggestedPhaseSpec
        let boundary = phaseSpec.dietaryBoundary
        let phase = RegimenPhase(
            stageKind: phaseSpec.resolvedStageKind,
            phaseName: phaseSpec.phaseName,
            therapeuticPrinciple: phaseSpec.therapeuticPrinciple,
            exitCriteria: phaseSpec.exitCriteria,
            nextStageHint: phaseSpec.nextStageHint,
            startDate: .now,
            plannedDays: phaseSpec.normalizedPlannedDays,
            status: .active,
            triggerSummary: "首次四诊建档（\(profile.assessmentMethod) · \(source.rawValue)）",
            greenLightFoods: boundary.greenLightFoods,
            yellowLightFoods: boundary.yellowLightLimit,
            redLightFoods: boundary.redLightAvoid,
            dietaryFlexibilityNote: boundary.flexibilityNote
        )
        modelContext.insert(phase)

        let evolutionRecord = ConstitutionEvolutionRecord(
            date: .now,
            phaseName: phase.phaseName,
            stageKind: phase.stageKind,
            therapeuticPrinciple: phase.therapeuticPrinciple,
            outcomeTitle: "首次四诊建档",
            clinicalNote: "\(response.plainDiagnosis) 思路：\(response.strategyOverview)",
            constitutionSnapshotTags: response.allConstitutionTags,
            deltaSummary: response.baselineDeltaSummary,
            toleranceNote: response.baselineToleranceNote
        )
        modelContext.insert(evolutionRecord)

        let solar = SolarTermCalculator.term(for: .now)
        let snapshot = DailyContextSnapshot(
            date: .now,
            weatherTempC: weatherTempC,
            weatherCondition: weatherCondition,
            city: city,
            weatherHumidity: weatherHumidity,
            weatherWindSpeedKmh: weatherWindKmh,
            weatherSource: weatherSource,
            solarTermName: solar.name,
            healthLatestWeightKG: weightKG,
            healthAvgRestingHR: healthBaseline.avgRestingHeartRateBPM,
            healthAvgHRVSDNN: healthBaseline.avgHRVSDNNMs,
            healthAvgSleepHours14d: healthBaseline.avgSleepHours,
            healthSleepRegularityScore: healthBaseline.sleepRegularityScore,
            healthWristTempDeviationC: healthBaseline.avgWristTempDeviationC,
            healthMenstrualTrendNote: healthBaseline.menstrualTrendNote ?? "",
            healthBaselineSummary: healthBaseline.hasMeaningfulData ? healthBaseline.promptLine : "",
            userReportedSymptoms: [],
            recoveryPhase: phase.badgeText(for: .now),
            therapeuticPrinciple: phase.therapeuticPrinciple,
            regimenPhase: phase
        )
        modelContext.insert(snapshot)

        var cards: [ActionCard] = []
        for (index, item) in response.initialDayCards.enumerated() {
            let adapted = DietaryAdaptationHelper.adaptPayload(
                item,
                diningEnvironment: diningEnvironment,
                dietaryPreferences: selectedDietPrefs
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
                snapshot: snapshot
            )
            modelContext.insert(card)
            cards.append(card)
        }
        snapshot.actionCards = cards

        try? modelContext.save()
    }

    private func enterWithDemoProfile() {
        clearExistingUserDataForRebuild()
        MockDataSeeder.seedIfNeeded(in: modelContext)
        HapticFeedback.impact(.light)
        onCompleted()
    }

    private func clearExistingUserDataForRebuild() {
        let profiles = (try? modelContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
        profiles.forEach { modelContext.delete($0) }

        let phases = (try? modelContext.fetch(FetchDescriptor<RegimenPhase>())) ?? []
        phases.forEach { modelContext.delete($0) }

        let snapshots = (try? modelContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
        snapshots.forEach { modelContext.delete($0) }

        let records = (try? modelContext.fetch(FetchDescriptor<ConstitutionEvolutionRecord>())) ?? []
        records.forEach { modelContext.delete($0) }
    }

    private func syncHealthBaselineInOnboarding(preferWeightPrefill: Bool) async {
        if preferWeightPrefill {
            isSyncingHealthWeight = true
        } else {
            isSyncingHealthBaseline = true
        }
        defer {
            isSyncingHealthWeight = false
            isSyncingHealthBaseline = false
        }

        let data = await HealthKitSyncService.shared.syncTodayMetrics()
        healthBaseline = data.baseline

        if preferWeightPrefill {
            if let weight = data.latestWeightKG {
                weightKG = weight
                healthFillMessage = data.baseline.hasMeaningfulData
                    ? String(format: "已读取体重 %.1f kg，并同步 14 天生理基线", weight)
                    : String(format: "已从 Apple 健康读取当前体重：%.1f kg", weight)
            } else {
                healthFillMessage = data.statusMessage
            }
        }

        healthBaselineStatusMessage = data.baseline.hasMeaningfulData
            ? data.baseline.summaryLine
            : data.statusMessage
    }

    @ViewBuilder
    private func onboardingHealthBaselineCard(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !compact {
                Text(healthBaseline.summaryLine)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuraTheme.primaryText)
            }

            HStack(spacing: 8) {
                baselineChip(
                    title: "心率",
                    value: healthBaseline.avgRestingHeartRateBPM.map { String(format: "%.0f", $0) } ?? "—"
                )
                baselineChip(
                    title: "HRV",
                    value: healthBaseline.avgHRVSDNNMs.map { String(format: "%.0f", $0) } ?? "—"
                )
                baselineChip(
                    title: "睡眠",
                    value: healthBaseline.avgSleepHours.map { String(format: "%.1fh", $0) } ?? "—"
                )
                baselineChip(
                    title: "规律",
                    value: healthBaseline.sleepRegularityScore.map { String(format: "%.0f", $0) } ?? "—"
                )
            }

            if !compact, let firstHint = healthBaseline.tcmCrossValidationHints.first {
                Text(firstHint)
                    .font(.caption2)
                    .foregroundStyle(AuraTheme.inkSlate)
                    .lineLimit(3)
            }
        }
        .padding(compact ? 10 : 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func baselineChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AuraTheme.secondaryText)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AuraTheme.primaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fetchWeatherInOnboarding() async {
        isFetchingWeather = true
        defer { isFetchingWeather = false }

        if let weather = await WeatherContextService.shared.fetchCurrentWeather() {
            city = weather.city
            weatherTempC = weather.tempC
            weatherCondition = weather.condition
            weatherHumidity = weather.humidityPercent
            weatherWindKmh = weather.windSpeedKmh
            weatherSource = weather.source
            weatherStatusMessage = "已同步 \(weather.city) \(Int(weather.tempC.rounded()))°C \(weather.condition)（\(weather.source)）"
        } else {
            weatherStatusMessage = "暂未获取定位，将默认按 \(city) \(Int(weatherTempC.rounded()))°C 作为气候基线。"
        }
    }

    private func enableNotificationsInOnboarding() async {
        let granted = await GentleNotificationService.shared.requestAuthorization()
        notificationEnabled = granted
        var prefs = NotificationPreferences.load()
        prefs.isEnabled = granted
        prefs.save()
        notificationStatusMessage = granted ? "温和提醒已准备就绪。" : "未获得通知权限，后续可在首页铃铛设置。"
    }

    private func recognizeReportPhoto(_ item: PhotosPickerItem) async {
        isRecognizingReport = true
        defer { isRecognizingReport = false }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data),
              let text = try? await ConstitutionReportParser.recognizeText(from: image) else {
            return
        }
        reportText = text
        let parsed = ConstitutionReportParser.parse(text: text)
        if let h = parsed.heightCM { heightCM = h }
        if let w = parsed.weightKG { weightKG = w }
        if let tw = parsed.targetWeightKG { targetWeightKG = tw }
    }

    private func consultAdvisoryCard(
        icon: String,
        tint: Color,
        title: String,
        bodyText: String,
        footerBadge: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(AuraTheme.primaryText)

            Text(bodyText)
                .font(.subheadline)
                .foregroundStyle(AuraTheme.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            Text(footerBadge)
                .font(.caption)
                .foregroundStyle(AuraTheme.secondaryText)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private func boundaryRow(label: String, items: [String], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)

            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(items, id: \.self) { item in
                    Text(item)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(tint.opacity(0.11), in: Capsule())
                }
            }
        }
    }
}

private struct SelectableChipsWrap: View {
    let presets: [String]
    @Binding var selected: [String]
    let tint: Color

    private var allDisplayItems: [String] {
        var merged = presets
        for custom in selected where !merged.contains(custom) {
            merged.append(custom)
        }
        return merged
    }

    var body: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(allDisplayItems, id: \.self) { item in
                let isSelected = selected.contains(item)
                let isCustom = !presets.contains(item)
                Button {
                    HapticFeedback.impact(.light)
                    if isSelected {
                        selected.removeAll { $0 == item }
                    } else {
                        selected.append(item)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(item)
                            .font(.caption.weight(.medium))
                        if isCustom && isSelected {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                        }
                    }
                    .foregroundStyle(isSelected ? .white : AuraTheme.primaryText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(isSelected ? tint : AuraTheme.subtleSurface, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    OnboardingFlowView(onCompleted: {})
        .modelContainer(PreviewSupport.makeContainer())
}
