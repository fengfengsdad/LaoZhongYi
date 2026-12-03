import SwiftData
import SwiftUI
import UIKit

struct NowFocusCardView: View {
    let action: MicroBalanceAction
    let isDone: Bool
    let onMarkDone: () -> Void
    let onSwap: () -> Void

    @State private var showWhyDetail: Bool = false
    @State private var copiedNote: Bool = false

    private var accentColor: Color {
        action.kind.accentColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Label("\(action.kind.rawValue) · \(action.timeHint)", systemImage: action.kind.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(accentColor.opacity(0.13), in: Capsule())

                Spacer()

                Button {
                    HapticFeedback.impact(.light)
                    onSwap()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption2.weight(.semibold))
                        Text("换一件")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(AuraTheme.secondaryText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(AuraTheme.subtleSurface, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("换一件配平小事")

                Button {
                    HapticFeedback.impact(.medium)
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                        onMarkDone()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                            .font(.subheadline)
                        Text(isDone ? "已顺好" : "顺手做了")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(isDone ? .white : AuraTheme.sageGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        isDone ? AuraTheme.sageGreen : AuraTheme.sageGreen.opacity(0.12),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
            }

            Text(action.title)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .foregroundStyle(isDone ? AuraTheme.secondaryText : AuraTheme.primaryText)

            Text(action.detail)
                .font(.subheadline)
                .foregroundStyle(AuraTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            if !action.takeawayKeywords.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(action.takeawayKeywords, id: \.self) { kw in
                            Text(kw)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(AuraTheme.primaryText)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(AuraTheme.subtleSurface, in: Capsule())
                        }
                    }

                    if let orderNote = action.takeawayOrderNote {
                        Button {
                            UIPasteboard.general.string = orderNote
                            HapticFeedback.impact(.light)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                copiedNote = true
                            }
                            Task {
                                try? await Task.sleep(for: .seconds(1.8))
                                await MainActor.run { copiedNote = false }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: copiedNote ? "checkmark" : "doc.on.doc")
                                    .font(.caption2)
                                Text(copiedNote ? "已复制外卖备注" : "复制备注：\(orderNote)")
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(AuraTheme.sageGreen)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(AuraTheme.sageGreen.opacity(0.11), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showWhyDetail.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: showWhyDetail ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                    Text(showWhyDetail ? "收起" : "为什么推荐做这件")
                        .font(.caption2.weight(.medium))
                }
                .foregroundStyle(AuraTheme.secondaryText)
            }
            .buttonStyle(.plain)

            if showWhyDetail {
                Text(action.whyNote)
                    .font(.caption)
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AuraTheme.subtleSurface.opacity(0.85), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AuraTheme.hairline, lineWidth: 1)
        )
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    let vibe = AuraBalanceEngine.computeVibeSnapshot(profile: profiles.first, snapshot: snapshots.first!)
    let action = AuraBalanceEngine.pickMicroBalanceAction(for: vibe, profile: profiles.first, snapshot: snapshots.first!)

    return ZStack {
        AuraTheme.canvasBackground.ignoresSafeArea()
        NowFocusCardView(action: action, isDone: false, onMarkDone: {}, onSwap: {})
            .padding()
    }
}
