import SwiftUI

/// 器质性红线熔断提示抽屉（保留第 0 层临床边界清晰度 + 透雾宣纸手札质感 + 朱砂紧迫强调）。
struct RedFlagWarningSheet: View {
    @Environment(\.dismiss) private var dismiss

    let assessment: RedFlagAssessment
    let onPauseAndLog: () -> Void
    let onOverrideFalsePositive: () -> Void

    @State private var measuredContentHeight: CGFloat = 420
    @State private var measuredFooterHeight: CGFloat = 96

    private let alertAccent = Color(red: 0.76, green: 0.22, blue: 0.20)

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + measuredFooterHeight + 20, 460), 680)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                alertHeroCard
                guidanceCard
                falsePositiveCard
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
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(alertAccent)

            VStack(alignment: .leading, spacing: 2) {
                Text("安全提醒")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text(assessment.category.rawValue)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(alertAccent)
            }

            Spacer()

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
            .accessibilityLabel("关闭")
        }
    }

    // MARK: - Alert Hero Card

    private var alertHeroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(assessment.headline)
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Text("「\(assessment.userInput)」")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if !assessment.matchedKeywords.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    Text("留意到：")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    ForEach(assessment.matchedKeywords, id: \.self) { kw in
                        Text(kw)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(alertAccent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(alertAccent.opacity(0.11), in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(alertAccent.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Guidance Card

    private var guidanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("建议先线下确认")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            Text(assessment.medicalGuidance)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            Text(assessment.suggestedDepartment)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(alertAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alertAccent.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - False Positive Hint

    private var falsePositiveCard: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 13, weight: .light))
                .foregroundStyle(AuraTheme.secondaryText)
                .padding(.top, 2)

            Text(assessment.falsePositiveHint)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.50), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Bottom Footer

    private var bottomFooter: some View {
        VStack(spacing: 8) {
            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            VStack(spacing: 8) {
                Button {
                    HapticFeedback.notify(.warning)
                    onPauseAndLog()
                    dismiss()
                } label: {
                    Text("暂缓今日食疗运动并记录观察")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(alertAccent, in: Capsule())
                }
                .buttonStyle(.plain)

                if assessment.allowsOverrideAsMild {
                    Button {
                        dismiss()
                        onOverrideFalsePositive()
                    } label: {
                        Text("已确认是食物或药物染色（如猪血、铁剂），继续温和调理")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
        .overlay(Color.white.opacity(0.38))
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            RedFlagWarningSheet(
                assessment: RedFlagDetector.evaluate(input: "昨晚吃坏肚子了，今天大便黑黏")!,
                onPauseAndLog: {},
                onOverrideFalsePositive: {}
            )
        }
}
