import SwiftData
import SwiftUI

/// 动态微调确认抽屉（透雾宣纸手札 + 自适应单阶梯高度 + 去彩色徽章和病历腔）。
struct AdjustmentDiffSheet: View {
    let proposal: AdjustmentProposal
    let onApply: () -> Void
    let onCancel: () -> Void

    @State private var measuredContentHeight: CGFloat = 460
    @State private var measuredFooterHeight: CGFloat = 104

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + measuredFooterHeight + 20, 460), 680)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                summaryCard

                ForEach(proposal.diffs) { diff in
                    diffCard(diff)
                }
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
                Text("为你微调了 \(proposal.diffs.count) 项安排")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("\(proposal.phaseSpec.phaseName) · 预计 \(proposal.phaseSpec.normalizedPlannedDays) 天")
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
            .accessibilityLabel("关闭")
        }
    }

    // MARK: - Summary Card

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("「\(proposal.userInput)」")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let triageSummary = proposal.triageSummary, !triageSummary.isEmpty {
                Text("结合你的反馈 · \(triageSummary)")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("这几天的重点：\(proposal.phaseSpec.therapeuticPrinciple)")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                    .lineSpacing(3)

                Text("恢复参考：\(proposal.phaseSpec.exitCriteria)")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.48), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if !proposal.summary.isEmpty {
                Text(proposal.summary)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Diff Card

    private func diffCard(_ diff: CardAdjustmentDiff) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(diff.dayLabel) · \(diff.category.displayName) · \(diff.timeSlot)")
                .font(.system(size: 11.5, weight: .regular))
                .tracking(0.4)
                .foregroundStyle(AuraTheme.secondaryText)

            if let previousTitle = diff.previousTitle {
                Text("原本：\(previousTitle)")
                    .font(.system(size: 12.5, weight: .regular))
                    .strikethrough()
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.8))
            }

            Text(diff.updatedTitle)
                .font(.system(size: 16, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            Text(diff.updatedDetail)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Text("— \(diff.updatedReasoning)")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.9))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Bottom Footer

    private var bottomFooter: some View {
        VStack(spacing: 8) {
            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            VStack(spacing: 8) {
                Button {
                    HapticFeedback.notify(.success)
                    onApply()
                } label: {
                    Text("应用这些微调")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(AuraTheme.primaryText.opacity(0.88), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    HapticFeedback.impact(.light)
                    onCancel()
                } label: {
                    Text("先保持原样")
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
        .overlay(Color.white.opacity(0.38))
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    let proposal = LocalContextPlanner.proposeAdjustment(
        input: "昨晚熬夜吃了螃蟹、大便发黏",
        hasAttachedImage: false,
        profile: profiles.first,
        snapshot: snapshots.first!
    )

    return Color.clear
        .sheet(isPresented: .constant(true)) {
            AdjustmentDiffSheet(
                proposal: proposal,
                onApply: {},
                onCancel: {}
            )
        }
}
