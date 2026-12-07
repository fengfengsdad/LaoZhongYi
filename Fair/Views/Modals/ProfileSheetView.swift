import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// 个人资料与偏好抽屉（透雾宣纸手札风 + 无边框 + 墨炭选择与大白话表达）。
struct ProfileSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var profile: UserConstitutionProfile
    var onRequestRefreshToday: (() -> Void)? = nil
    @Query(sort: \ConstitutionEvolutionRecord.date, order: .forward) private var evolutionRecords: [ConstitutionEvolutionRecord]

    @State private var reportText: String = ""
    @State private var selectedReportImage: PhotosPickerItem?
    @State private var isRecognizingImage: Bool = false
    @State private var parseBannerMessage: String?

    @State private var newDietTag: String = ""
    @State private var newFitnessTag: String = ""
    @State private var newSymptomTag: String = ""

    @State private var initialDiningEnvironment: String = ""
    @State private var initialDietaryPreferences: [String] = []
    @State private var initialFitnessPreferences: [String] = []
    @State private var initialHealthSafetyFlags: [String] = []
    @State private var initialCustomSymptoms: [String] = []
    @State private var showRefreshPrompt: Bool = false

    private let diningOptions = ["居家做饭", "外卖", "食堂"]

    private var hasKeyConstraintChanges: Bool {
        profile.diningEnvironment != initialDiningEnvironment
            || profile.dietaryPreferences != initialDietaryPreferences
            || profile.fitnessPreferences != initialFitnessPreferences
            || profile.healthSafetyFlags != initialHealthSafetyFlags
            || profile.customSymptoms != initialCustomSymptoms
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                basicsSection
                safetyGateSection
                preferencesSection
                constitutionAndSymptomsSection
                evolutionSection
                reportImportSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color.white.opacity(0.46))
        }
        .environment(\.colorScheme, .light)
        .onAppear {
            initialDiningEnvironment = profile.diningEnvironment
            initialDietaryPreferences = profile.dietaryPreferences
            initialFitnessPreferences = profile.fitnessPreferences
            initialHealthSafetyFlags = profile.healthSafetyFlags
            initialCustomSymptoms = profile.customSymptoms
        }
        .alert("已更新个人偏好", isPresented: $showRefreshPrompt) {
            Button("按新设置更新今日") {
                onRequestRefreshToday?()
                dismiss()
            }
            Button("仅保存", role: .cancel) {
                dismiss()
            }
        } message: {
            Text("检测到忌口、就餐场景或特别留意项有变化，是否按新设置更新今日未完成的参考安排？（已完成的不会改动）")
        }
        .onChange(of: selectedReportImage) { _, newItem in
            guard let newItem else { return }
            Task {
                await handleReportImageSelection(newItem)
            }
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("个人资料与偏好")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("每一次微调都会融入日常建议")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Spacer(minLength: 6)

            Button {
                HapticFeedback.impact(.light)
                handleDone()
            } label: {
                Text("完成")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                HapticFeedback.impact(.light)
                handleDone()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
        .padding(.top, 4)
    }

    private func handleDone() {
        profile.updatedAt = .now
        if hasKeyConstraintChanges, onRequestRefreshToday != nil {
            showRefreshPrompt = true
        } else {
            dismiss()
        }
    }

    // MARK: - 1. 日常就餐与基础资料

    private var basicsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("日常就餐与基础资料")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            VStack(alignment: .leading, spacing: 8) {
                Text("平时多怎么吃")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)

                HStack(spacing: 8) {
                    ForEach(diningOptions, id: \.self) { option in
                        let isSelected = profile.diningEnvironment == option
                        Button {
                            HapticFeedback.impact(.light)
                            profile.diningEnvironment = option
                        } label: {
                            Text(option)
                                .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.84))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.60),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            sectionDivider

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("性别")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    HStack(spacing: 6) {
                        ForEach(UserConstitutionProfile.genderOptions, id: \.self) { option in
                            let isSelected = profile.gender == option
                            Button {
                                HapticFeedback.impact(.light)
                                profile.gender = option
                            } label: {
                                Text(option)
                                    .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                                    .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.84))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.60),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .leading, spacing: 6) {
                    Text("年龄段")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    Menu {
                        ForEach(UserConstitutionProfile.ageRangeOptions, id: \.self) { option in
                            Button(option) {
                                profile.ageRange = option
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(profile.ageRange)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(AuraTheme.primaryText)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(AuraTheme.secondaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.66), in: Capsule())
                    }
                }
            }

            sectionDivider

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("身形参考（选填）")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    Spacer()

                    if profile.heightCM > 0 && profile.weightKG > 0 {
                        Text(String(format: "BMI %.1f", profile.bmi))
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                    }
                }

                HStack(spacing: 10) {
                    metricBox(title: "身高 cm", value: $profile.heightCM)
                    metricBox(title: "体重 kg", value: $profile.weightKG)
                    metricBox(title: "心仪 kg", value: $profile.targetWeightKG)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    private func metricBox(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .font(.system(size: 16, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 2. 特别留意的阶段与界限

    private var safetyGateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("特别留意的阶段与界限")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
                Spacer()
                if !profile.healthSafetyFlags.isEmpty {
                    Text("已选 \(profile.healthSafetyFlags.count) 项")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            }

            Text("帮你自动避开孕哺禁忌、生理期寒凉、控糖高升糖或痛风高嘌呤食物")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(UserConstitutionProfile.safetyFlagPresets, id: \.self) { flag in
                    let isSelected = profile.healthSafetyFlags.contains(flag)
                    Button {
                        HapticFeedback.impact(.light)
                        if isSelected {
                            profile.healthSafetyFlags.removeAll { $0 == flag }
                        } else {
                            profile.healthSafetyFlags.append(flag)
                        }
                    } label: {
                        Text(flag)
                            .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                            .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.84))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.60),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - 3. 饮食忌口与运动偏好

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("饮食忌口与运动偏好")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            VStack(alignment: .leading, spacing: 8) {
                Text("忌口与饮食习惯")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)

                if !profile.dietaryPreferences.isEmpty {
                    FlowTagsView(tags: profile.dietaryPreferences) { tag in
                        profile.dietaryPreferences.removeAll { $0 == tag }
                    }
                }

                HStack(spacing: 8) {
                    TextField("添加忌口或偏好（如：忌冰饮）", text: $newDietTag)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .submitLabel(.done)
                        .onSubmit { addDietTag() }

                    Button {
                        addDietTag()
                    } label: {
                        Text("添加")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                newDietTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? AuraTheme.primaryText.opacity(0.28)
                                : AuraTheme.primaryText.opacity(0.86),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(newDietTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            sectionDivider

            VStack(alignment: .leading, spacing: 8) {
                Text("运动方式与习惯")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)

                if !profile.fitnessPreferences.isEmpty {
                    FlowTagsView(tags: profile.fitnessPreferences) { tag in
                        profile.fitnessPreferences.removeAll { $0 == tag }
                    }
                }

                HStack(spacing: 8) {
                    TextField("添加运动偏好（如：居家轻拉伸）", text: $newFitnessTag)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .submitLabel(.done)
                        .onSubmit { addFitnessTag() }

                    Button {
                        addFitnessTag()
                    } label: {
                        Text("添加")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                newFitnessTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? AuraTheme.primaryText.opacity(0.28)
                                : AuraTheme.primaryText.opacity(0.86),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(newFitnessTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    private func addDietTag() {
        let trimmed = newDietTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !profile.dietaryPreferences.contains(trimmed) else { return }
        profile.dietaryPreferences.append(trimmed)
        newDietTag = ""
    }

    private func addFitnessTag() {
        let trimmed = newFitnessTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !profile.fitnessPreferences.contains(trimmed) else { return }
        profile.fitnessPreferences.append(trimmed)
        newFitnessTag = ""
    }

    // MARK: - 4. 气韵特征与日常小困扰

    private var constitutionAndSymptomsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("气韵特征与日常小困扰")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            if !profile.constitutionTags.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("身体底色标签")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    FlowTagsView(tags: profile.constitutionTags) { tag in
                        profile.constitutionTags.removeAll { $0 == tag }
                    }
                }

                sectionDivider
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("这些平时放在心上的小状况，也会在顺时饮品与晚间建议里顺手照顾到")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                if !profile.customSymptoms.isEmpty {
                    FlowTagsView(tags: profile.customSymptoms) { tag in
                        profile.customSymptoms.removeAll { $0 == tag }
                    }
                }

                HStack(spacing: 8) {
                    TextField("添加日常小状况（如：脚易出汗、晨起有痰）", text: $newSymptomTag)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .submitLabel(.done)
                        .onSubmit { addSymptomTag() }

                    Button {
                        addSymptomTag()
                    } label: {
                        Text("添加")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                newSymptomTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? AuraTheme.primaryText.opacity(0.28)
                                : AuraTheme.primaryText.opacity(0.86),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(newSymptomTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    private func addSymptomTag() {
        let trimmed = newSymptomTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !profile.customSymptoms.contains(trimmed) else { return }
        profile.customSymptoms.append(trimmed)
        newSymptomTag = ""
    }

    // MARK: - 5. 过往变化与身体偏好

    private var evolutionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("过往变化与身体偏好")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
                Spacer()
                if !evolutionRecords.isEmpty {
                    Text("\(evolutionRecords.count) 条记录")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            }

            if let latest = evolutionRecords.last {
                Text("最近变化：\(latest.deltaSummary)")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !profile.toleranceNotes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("身体偏爱或敏感的反馈")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    FlowTagsView(tags: profile.toleranceNotes) { note in
                        profile.toleranceNotes.removeAll { $0 == note }
                    }
                }
            } else if evolutionRecords.isEmpty {
                Text("每次聊过这阵子的变化后，都会慢慢记住哪些茶饮和运动更合你的脾胃。")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - 6. 导入体检或体质摘要

    private var reportImportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("导入体检或体质摘要")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                let recognizing = isRecognizingImage
                PhotosPicker(selection: $selectedReportImage, matching: .images) {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle")
                            .font(.system(size: 11, weight: .light))
                        Text(recognizing ? "识别中…" : "截图识别")
                            .font(.system(size: 12, weight: .regular))
                    }
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.82))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.66), in: Capsule())
                }
                .disabled(recognizing)
            }

            Text("粘贴体质测算或体检摘要，或上传截图，自动提取标签与忌口。")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)

            TextEditor(text: $reportText)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .frame(minHeight: 92)
                .padding(10)
                .scrollContentBackground(.hidden)
                .background(Color.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if reportText.isEmpty {
                        Text("示例：身高176.5cm，体重85kg，目标75kg，痰湿质，忌生冷海鲜，偏好游泳和轻拉伸。")
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.65))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 16)
                            .allowsHitTesting(false)
                    }
                }

            if let parseBannerMessage {
                Text(parseBannerMessage)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.sageGreen)
            }

            HStack(spacing: 10) {
                Button {
                    reportText = "身高176.5cm，体重85kg，目标体重75kg，痰湿质，轻微气虚，肠胃敏感；忌生冷油腻与寒凉海鲜；适合室外游泳、居家轻抗阻。"
                } label: {
                    Text("填入示例")
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.60), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    applyParsedReport()
                } label: {
                    Text("解析并同步")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            reportText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? AuraTheme.primaryText.opacity(0.28)
                            : AuraTheme.primaryText.opacity(0.86),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .disabled(reportText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    private var sectionDivider: some View {
        Rectangle()
            .fill(AuraTheme.primaryText.opacity(0.06))
            .frame(height: 0.5)
    }

    // MARK: - OCR & Parsing

    private func handleReportImageSelection(_ item: PhotosPickerItem) async {
        isRecognizingImage = true
        defer { isRecognizingImage = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                parseBannerMessage = "未能读取所选图片，请重试。"
                return
            }
            let text = try await ConstitutionReportParser.recognizeText(from: image)
            if text.isEmpty {
                parseBannerMessage = "未在截图中识别到有效文字，可直接粘贴文本。"
            } else {
                reportText = text
                parseBannerMessage = "已完成截图文字识别，点击「解析并同步」即可写入。"
            }
        } catch {
            parseBannerMessage = "截图识别失败：\(error.localizedDescription)"
        }
    }

    private func applyParsedReport() {
        let parsed = ConstitutionReportParser.parse(text: reportText)

        if let h = parsed.heightCM { profile.heightCM = h }
        if let w = parsed.weightKG { profile.weightKG = w }
        if let tw = parsed.targetWeightKG { profile.targetWeightKG = tw }

        if !parsed.constitutionTags.isEmpty {
            profile.constitutionTags = parsed.constitutionTags
        }
        for item in parsed.dietaryPreferences where !profile.dietaryPreferences.contains(item) {
            profile.dietaryPreferences.append(item)
        }
        for item in parsed.fitnessPreferences where !profile.fitnessPreferences.contains(item) {
            profile.fitnessPreferences.append(item)
        }

        profile.rawReportSummary = parsed.extractedText
        profile.constitutionConfidencePercent = max(profile.constitutionConfidencePercent, 84)
        profile.assessmentMethod = "报告解析"
        profile.needsCalibrationTrial = false
        profile.updatedAt = .now
        HapticFeedback.notify(.success)
        parseBannerMessage = "已同步更新 \(parsed.constitutionTags.count) 项个人特点。"
    }
}

private struct FlowTagsView: View {
    let tags: [String]
    let onRemove: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(tags, id: \.self) { tag in
                HStack(spacing: 5) {
                    Text(tag)
                        .font(.system(size: 12.5, weight: .regular))
                    Button {
                        HapticFeedback.impact(.light)
                        onRemove(tag)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(AuraTheme.secondaryText)
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.64), in: Capsule())
            }
        }
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    return Color.clear
        .sheet(isPresented: .constant(true)) {
            ProfileSheetView(profile: profiles.first!)
                .modelContainer(container)
        }
}
