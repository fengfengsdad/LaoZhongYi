import SwiftUI

struct BalanceGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    let guide: BalanceGuideResult
    let onCommitIndulge: () -> Void
    let onChooseAlternative: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. 零说教底气回应
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(guide.verdictBadge)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuraTheme.sageGreen)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(AuraTheme.sageGreen.opacity(0.13), in: Capsule())

                            Spacer()

                            Text(guide.source.rawValue)
                                .font(.caption2)
                                .foregroundStyle(AuraTheme.secondaryText)
                        }

                        Text("「\(guide.userInput)」")
                            .font(.subheadline)
                            .foregroundStyle(AuraTheme.secondaryText)

                        Text(guide.empathyHeadline)
                            .font(.system(.title3, design: .serif, weight: .semibold))
                            .foregroundStyle(AuraTheme.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))

                    // 2. 这样点最舒服
                    VStack(alignment: .leading, spacing: 10) {
                        Label("这样点单最舒服", systemImage: "bag.fill")
                            .font(.headline)
                            .foregroundStyle(AuraTheme.primaryText)

                        ForEach(Array(guide.orderTips.enumerated()), id: \.offset) { index, tip in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 20, height: 20)
                                    .background(AuraTheme.sageGreen, in: Circle())

                                Text(tip)
                                    .font(.subheadline)
                                    .foregroundStyle(AuraTheme.primaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))

                    // 3. 之后怎么找回平衡
                    VStack(alignment: .leading, spacing: 8) {
                        Label("之后怎么找回平衡", systemImage: "leaf.fill")
                            .font(.headline)
                            .foregroundStyle(AuraTheme.primaryText)

                        Text(guide.counterBalanceTip)
                            .font(.subheadline)
                            .foregroundStyle(AuraTheme.primaryText.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)

                        if !guide.dinnerGentleTitle.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.caption2)
                                    .foregroundStyle(AuraTheme.warmGinger)
                                Text("下一餐可顺手调为：\(guide.dinnerGentleTitle)")
                                    .font(.caption)
                                    .foregroundStyle(AuraTheme.secondaryText)
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AuraTheme.warmGinger.opacity(0.09), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AuraTheme.warmGinger.opacity(0.28), lineWidth: 1))
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .background(AuraTheme.canvasBackground.ignoresSafeArea())
            .navigationTitle("找回平衡指南")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("先看看") {
                        dismiss()
                    }
                    .foregroundStyle(AuraTheme.secondaryText)
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        HapticFeedback.notify(.success)
                        onCommitIndulge()
                        dismiss()
                    } label: {
                        Text("就这样，帮我记着找回")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AuraTheme.sageGreen, in: Capsule())
                    }

                    Button {
                        HapticFeedback.impact(.light)
                        onChooseAlternative()
                        dismiss()
                    } label: {
                        VStack(spacing: 2) {
                            Text("换个不难受的解馋")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AuraTheme.primaryText)
                            Text(guide.swapAlternativeTitle)
                                .font(.caption2)
                                .foregroundStyle(AuraTheme.secondaryText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AuraTheme.subtleSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(AuraTheme.canvasBackground.opacity(0.96))
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
    return BalanceGuideSheet(
        guide: AuraBalanceEngine.makeResult(from: sample, userInput: "下午想喝奶茶", source: .offlineDemo),
        onCommitIndulge: {},
        onChooseAlternative: {}
    )
}
