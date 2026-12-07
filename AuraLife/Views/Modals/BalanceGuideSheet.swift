import SwiftUI

struct BalanceGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    let guide: BalanceGuideResult
    let onCommitIndulge: () -> Void
    let onChooseAlternative: () -> Void

    @State private var measuredContentHeight: CGFloat = 390
    @State private var measuredFooterHeight: CGFloat = 128

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + measuredFooterHeight + 18, 380), 640)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // 1. 顶部极简开场（无系统导航栏，去绿胶囊）
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(AuraTheme.primaryText.opacity(0.35))
                                .frame(width: 5, height: 5)
                            Text(guide.verdictBadge)
                                .font(.system(size: 12, weight: .regular))
                                .tracking(0.6)
                                .foregroundStyle(AuraTheme.secondaryText)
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

                    Text("「\(guide.userInput)」")
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                    Text(guide.empathyHeadline)
                        .font(.system(size: 18, weight: .medium, design: .serif))
                        .foregroundStyle(AuraTheme.primaryText)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 8)

                // 2. 此刻这样最舒服（透雾宣纸手札，去绿圆数字标）
                VStack(alignment: .leading, spacing: 12) {
                    Text("此刻这样最舒服")
                        .font(.system(size: 12, weight: .regular))
                        .tracking(1.0)
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                    VStack(alignment: .leading, spacing: 11) {
                        ForEach(Array(guide.orderTips.enumerated()), id: \.offset) { index, tip in
                            HStack(alignment: .top, spacing: 10) {
                                Text(String(format: "%02d", index + 1))
                                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.62))
                                    .padding(.top, 2)

                                Text(tip)
                                    .font(.system(size: 14, weight: .regular))
                                    .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                                    .lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .auraEditorialNote(cornerRadius: 20)

                // 3. 之后怎么找回平衡（极轻同源手札，去橙色边框）
                VStack(alignment: .leading, spacing: 8) {
                    Text("之后这样找回")
                        .font(.system(size: 12, weight: .regular))
                        .tracking(1.0)
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                    Text(guide.counterBalanceTip)
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    if !guide.dinnerGentleTitle.isEmpty {
                        Text("— 下一餐可顺手换为：\(guide.dinnerGentleTitle)")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                            .lineSpacing(2)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .auraEditorialNote(cornerRadius: 20)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 18)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                if newHeight > 100 {
                    measuredContentHeight = newHeight
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    HapticFeedback.notify(.success)
                    onCommitIndulge()
                    dismiss()
                } label: {
                    Text("记下，帮我之后找回")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AuraTheme.primaryText.opacity(0.88), in: Capsule())
                }
                .buttonStyle(.plain)

                if !guide.swapAlternativeTitle.isEmpty {
                    Button {
                        HapticFeedback.impact(.light)
                        onChooseAlternative()
                        dismiss()
                    } label: {
                        Text("换成更轻的 · \(guide.swapAlternativeTitle)")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(AuraTheme.primaryText.opacity(0.80))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.white.opacity(0.60), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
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
}

#Preview {
    let sample = AuraBalanceEngine.offlineBalanceGuideResponse(
        input: "下午想喝奶茶",
        vibeHeadline: "气韵清润 · 自在吃",
        allowanceLabel: "状态在线 · 可自在吃",
        profile: nil,
        snapshot: AISnapshotContext()
    )
    return ZStack {
        AuraFieldPalette.daylightBackground.ignoresSafeArea()
        BalanceGuideSheet(
            guide: AuraBalanceEngine.makeResult(from: sample, userInput: "下午想喝奶茶", source: .offlineDemo),
            onCommitIndulge: {},
            onChooseAlternative: {}
        )
    }
}
