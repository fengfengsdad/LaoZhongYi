import SwiftData
import SwiftUI

/// 首页阶段节奏复盘提示卡（去边框宣纸手札 + 柔和口语文案 + 墨炭 CTA）。
struct PhaseFollowUpBannerCard: View {
    let phase: RegimenPhase
    let referenceDate: Date
    let onStartFollowUp: () -> Void
    let onDismissToday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text("这一阶段的节奏 · \(phase.progressText(for: referenceDate))")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Button {
                    HapticFeedback.impact(.light)
                    onDismissToday()
                } label: {
                    Text("先按现在继续")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
                .buttonStyle(.plain)
            }

            Text("最近如果觉得：\(phase.exitCriteria)")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                HapticFeedback.impact(.light)
                onStartFollowUp()
            } label: {
                Text("聊聊这阵子变化")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let phase = RegimenPhase(
        stageKind: .acuteRelief,
        phaseName: "急性祛湿恢复期",
        therapeuticPrinciple: "温中散寒、先护胃气，暂缓减重与生冷",
        exitCriteria: "排便成形不黏腻、胃脘温暖无胀闷且精神恢复",
        startDate: Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now,
        plannedDays: 3
    )

    return ZStack {
        AuraFieldPalette.daylightBackground.ignoresSafeArea()
        PhaseFollowUpBannerCard(
            phase: phase,
            referenceDate: .now,
            onStartFollowUp: {},
            onDismissToday: {}
        )
        .padding()
    }
    .environment(\.colorScheme, .light)
    .modelContainer(container)
}
