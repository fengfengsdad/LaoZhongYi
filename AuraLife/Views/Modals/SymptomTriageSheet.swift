import SwiftUI

/// 多问一两个小细节（透雾宣纸手札 + 自适应单阶梯高度 + 墨炭选择）。
struct SymptomTriageSheet: View {
    let session: SymptomTriageSession
    let isSubmitting: Bool
    let onSubmitAnswers: ([AITriageAnswer], String) -> Void
    let onCancel: () -> Void

    @State private var selectedOptions: [String: String] = [:]
    @State private var extraNote: String = ""
    @State private var measuredContentHeight: CGFloat = 420
    @State private var measuredFooterHeight: CGFloat = 80

    private var allQuestionsAnswered: Bool {
        session.questions.allSatisfy { selectedOptions[$0.id] != nil }
    }

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + measuredFooterHeight + 20, 440), 680)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                headerCard

                ForEach(Array(session.questions.enumerated()), id: \.element.id) { index, item in
                    questionCard(index: index + 1, item: item)
                }

                extraNoteCard
            }
            .padding(.horizontal, 18)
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
            bottomFooter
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
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("多问一两个小细节")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("确认具体感受后，建议会更贴合你")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Spacer()

            Button {
                HapticFeedback.impact(.light)
                onCancel()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(isSubmitting)
            .accessibilityLabel("关闭")
        }
    }

    // MARK: - Intro Card

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("「\(session.userInput)」")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(session.clarificationReason)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Question Card

    private func questionCard(index: Int, item: AITriageQuestionPayload) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(index). \(item.question)")
                .font(.system(size: 14.5, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            VStack(spacing: 8) {
                ForEach(item.options, id: \.self) { option in
                    let isSelected = selectedOptions[item.id] == option
                    Button {
                        HapticFeedback.impact(.light)
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedOptions[item.id] = option
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Text(option)
                                .font(.system(size: 13.5, weight: isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.86))
                                .multilineTextAlignment(.leading)

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.58),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isSubmitting)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Extra Note Card

    private var extraNoteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("还有想补充的吗（选填）")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)

            TextField("例如：伴有轻微恶心 / 昨晚还喝了冰镇饮料", text: $extraNote)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .disabled(isSubmitting)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .auraEditorialNote(cornerRadius: 18)
    }

    // MARK: - Bottom Footer

    private var bottomFooter: some View {
        let canSubmit = allQuestionsAnswered && !isSubmitting

        return VStack(spacing: 0) {
            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            Button {
                let answers = session.questions.compactMap { q -> AITriageAnswer? in
                    guard let picked = selectedOptions[q.id] else { return nil }
                    return AITriageAnswer(id: q.id, question: q.question, selectedOption: picked)
                }
                HapticFeedback.impact(.medium)
                onSubmitAnswers(answers, extraNote)
            } label: {
                HStack(spacing: 8) {
                    if isSubmitting {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    }
                    Text(isSubmitting ? "正在为你整理建议…" : "确认并看调理建议")
                        .font(.system(size: 15, weight: .medium))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    AuraTheme.primaryText.opacity(canSubmit ? 0.88 : 0.32),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .background(.ultraThinMaterial)
        .overlay(Color.white.opacity(0.38))
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            SymptomTriageSheet(
                session: SymptomTriageSession(
                    userInput: "昨晚吃坏肚子了",
                    clarificationReason: "肠胃不舒服时偏寒和偏湿热的照顾方式刚好相反，先确认两个小感受：",
                    questions: [
                        AITriageQuestionPayload(
                            id: "gi_stool",
                            question: "腹部与排便更偏向哪种感受？",
                            options: ["偏水样清稀 / 腹部怕凉", "偏黏腻 / 肚子发闷发热", "只是胃胀隐痛 / 暂无腹泻"]
                        ),
                        AITriageQuestionPayload(
                            id: "gi_thermal",
                            question: "伴随的口渴与冷热感觉？",
                            options: ["偏怕冷手脚凉 / 想喝热的", "口干口苦 / 想喝凉水", "只是乏力 / 都不明显"]
                        )
                    ],
                    source: .offlineDemo
                ),
                isSubmitting: false,
                onSubmitAnswers: { _, _ in },
                onCancel: {}
            )
        }
}
