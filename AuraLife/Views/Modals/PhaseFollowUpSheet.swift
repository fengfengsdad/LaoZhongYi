import SwiftData
import SwiftUI

/// 阶段节奏复盘（去医院病历腔，统一为透雾宣纸手札风 + 紧凑自适应高度）。
struct PhaseFollowUpSheet: View {
    @Environment(\.dismiss) private var dismiss

    let currentPhase: RegimenPhase
    let snapshot: DailyContextSnapshot
    let profile: UserConstitutionProfile?
    let onApplyTransition: (FollowUpOutcome, String, AIPhaseTransitionResponse, AIServiceSource) -> Void

    @State private var selectedOutcome: FollowUpOutcome = .improved
    @State private var userNote: String = ""
    @State private var isEvaluating: Bool = false
    @State private var progressStatus: String?
    @State private var errorMessage: String?
    @State private var pendingRedFlag: RedFlagAssessment?
    @State private var evaluationResult: (response: AIPhaseTransitionResponse, source: AIServiceSource)?
    @State private var measuredContentHeight: CGFloat = 420
    @State private var measuredFooterHeight: CGFloat = 86

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + measuredFooterHeight + 20, 420), 660)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                topHeader

                if let result = evaluationResult {
                    transitionPreviewSection(result.response)
                } else {
                    currentPhaseSummaryCard
                    outcomeSelectionSection
                    noteInputSection
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.warmGinger)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                if newHeight > 120 {
                    measuredContentHeight = newHeight
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            bottomActionArea
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newHeight in
                    if newHeight > 40 {
                        measuredFooterHeight = newHeight
                    }
                }
        }
        .presentationDetents([.height(fittedDetentHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color.white.opacity(0.46))
        }
        .environment(\.colorScheme, .light)
        .sheet(item: $pendingRedFlag) { assessment in
            RedFlagWarningSheet(
                assessment: assessment,
                onPauseAndLog: {
                    dismiss()
                },
                onOverrideFalsePositive: {
                    Task {
                        await runEvaluation(bypassRedFlag: true)
                    }
                }
            )
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(evaluationResult == nil ? "聊聊这阵子变化" : "为你调整后的新节奏")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text(evaluationResult == nil ? "告诉我最近体感，顺手决定要不要换节奏" : "确认后会温柔更新接下来的顺时建议")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Spacer(minLength: 8)

            if evaluationResult != nil {
                Button("重选") {
                    HapticFeedback.impact(.light)
                    withAnimation(.easeInOut(duration: 0.2)) {
                        evaluationResult = nil
                    }
                }
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .buttonStyle(.plain)
            } else {
                Button {
                    HapticFeedback.impact(.light)
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .frame(width: 26, height: 26)
                        .background(Color.white.opacity(0.55), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(isEvaluating)
                .accessibilityLabel("关闭")
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Current Rhythm Summary

    private var currentPhaseSummaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(currentPhase.phaseName)
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text(currentPhase.progressText(for: snapshot.date))
                    .font(.system(size: 12, weight: .regular).monospacedDigit())
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Text(currentPhase.therapeuticPrinciple)
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(2.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 18)
    }

    // MARK: - Plain-Chinese Outcome Picker

    private var outcomeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("这阵子整体体感怎么样？")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.88))

            ForEach(FollowUpOutcome.allCases) { outcome in
                let isSelected = selectedOutcome == outcome
                Button {
                    HapticFeedback.impact(.light)
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedOutcome = outcome
                    }
                } label: {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plainTitle(for: outcome))
                                .font(.system(size: 14, weight: isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.88))

                            Text(plainSubtitle(for: outcome))
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.76) : AuraTheme.secondaryText)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: 6)

                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.62),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .shadow(color: Color.black.opacity(isSelected ? 0.06 : 0.025), radius: 8, x: 0, y: 3)
                }
                .buttonStyle(.plain)
                .disabled(isEvaluating)
            }
        }
    }

    private func plainTitle(for outcome: FollowUpOutcome) -> String {
        switch outcome {
        case .improved: return "明显轻快了，可以进入下一段"
        case .steadyContinue: return "稳稳的，先顺着现在继续"
        case .persistingOrWorse: return "还是不太舒服，想重新调一调"
        }
    }

    private func plainSubtitle(for outcome: FollowUpOutcome) -> String {
        switch outcome {
        case .improved: return "睡眠、肠胃或精力好转，温和往下一阶段走"
        case .steadyContinue: return "感觉还不错但想再稳几天，不急着大改"
        case .persistingOrWorse: return "有反复或新变化，帮你重新顺一下安排"
        }
    }

    // MARK: - Note Input

    private var noteInputSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Text("补充一点细节")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                Text("选填")
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            TextField("比如：午后没那么沉了，想恢复点轻量运动…", text: $userNote, axis: .vertical)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .lineLimit(2...4)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .disabled(isEvaluating)
        }
    }

    // MARK: - Transition Preview

    private func transitionPreviewSection(_ response: AIPhaseTransitionResponse) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text(currentPhase.phaseName)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.65))
                    Text("\(response.newPhaseSpec.phaseName) · \(response.newPhaseSpec.normalizedPlannedDays)天")
                        .font(.system(size: 13, weight: .medium, design: .serif))
                        .foregroundStyle(AuraTheme.primaryText)
                }

                Text(response.clinicalAssessment)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text(response.newPhaseSpec.therapeuticPrinciple)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.80))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                if !response.evolutionSpec.deltaSummary.isEmpty {
                    Text("— \(response.evolutionSpec.deltaSummary)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .lineSpacing(2)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .auraEditorialNote(cornerRadius: 20)

            if !response.cards.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("接下来顺手参考")
                        .font(.system(size: 12, weight: .regular))
                        .tracking(1.0)
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                    ForEach(Array(response.cards.prefix(3).enumerated()), id: \.offset) { idx, card in
                        HStack(alignment: .top, spacing: 10) {
                            Text(String(format: "%02d", idx + 1))
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                .foregroundStyle(AuraTheme.secondaryText.opacity(0.62))
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(card.title)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                                Text(card.actionDetail)
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundStyle(AuraTheme.secondaryText)
                                    .lineSpacing(2)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .auraEditorialNote(cornerRadius: 20)
            }
        }
    }

    // MARK: - Bottom CTA

    private var bottomActionArea: some View {
        Group {
            if let result = evaluationResult {
                Button {
                    HapticFeedback.notify(.success)
                    onApplyTransition(selectedOutcome, userNote, result.response, result.source)
                    dismiss()
                } label: {
                    Text("应用这个新节奏")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AuraTheme.primaryText.opacity(0.88), in: Capsule())
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    Task {
                        await runEvaluation()
                    }
                } label: {
                    HStack(spacing: 8) {
                        if isEvaluating {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        }
                        Text(isEvaluating ? (progressStatus ?? "正在结合近期状态看看…") : "帮我看看怎么调整")
                            .font(.system(size: 15, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        isEvaluating ? AuraTheme.primaryText.opacity(0.42) : AuraTheme.primaryText.opacity(0.88),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .disabled(isEvaluating)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    // MARK: - Evaluation

    private func runEvaluation(bypassRedFlag: Bool = false) async {
        if !bypassRedFlag, let redFlag = RedFlagDetector.evaluate(input: userNote) {
            HapticFeedback.notify(.warning)
            pendingRedFlag = redFlag
            return
        }

        isEvaluating = true
        errorMessage = nil
        progressStatus = "正在结合近期状态看看…"
        defer {
            isEvaluating = false
            progressStatus = nil
        }

        let profileContext = profile.map(AIProfileContext.init(profile:))
        let snapshotContext = AISnapshotContext(snapshot: snapshot)

        do {
            let result = try await AIService.shared.evaluatePhaseFollowUp(
                outcome: selectedOutcome,
                userNote: userNote,
                profile: profileContext,
                snapshot: snapshotContext,
                onStreamProgress: { status in
                    Task { @MainActor in
                        progressStatus = status
                    }
                }
            )
            withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                evaluationResult = (result.payload, result.source)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    let phase = RegimenPhase(
        stageKind: .maintenance,
        phaseName: "日常动态平衡期",
        therapeuticPrinciple: "顺应时令与日常体感，动态稳住饮食起居节奏",
        exitCriteria: "整体状态稳妥轻快，饮食作息从容舒适",
        startDate: Calendar.current.date(byAdding: .day, value: -2, to: .now) ?? .now,
        plannedDays: 14
    )

    return ZStack {
        AuraFieldPalette.daylightBackground.ignoresSafeArea()
        PhaseFollowUpSheet(
            currentPhase: phase,
            snapshot: snapshots.first!,
            profile: profiles.first,
            onApplyTransition: { _, _, _, _ in }
        )
    }
}
