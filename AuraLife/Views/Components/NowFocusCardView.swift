import SwiftData
import SwiftUI
import UIKit

struct NowFocusCardView: View {
    let action: MicroBalanceAction
    let isDone: Bool
    let onMarkDone: () -> Void
    let onSwap: () -> Void

    @State private var isExpanded: Bool = false
    @State private var copiedNote: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                HapticFeedback.impact(.light)
                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(isDone ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.30))
                                .frame(width: 5, height: 5)
                            Text(isDone ? "此刻已找回" : "此刻适合")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(AuraTheme.secondaryText)
                        }

                        Text(action.title)
                            .font(.system(size: 16, weight: .medium, design: .serif))
                            .foregroundStyle(isDone ? AuraTheme.secondaryText : AuraTheme.primaryText)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 10)

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.70))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(action.title)，\(isExpanded ? "收起详情" : "展开做法")")

            if isExpanded {
                VStack(alignment: .leading, spacing: 14) {
                    Rectangle()
                        .fill(AuraTheme.primaryText.opacity(0.06))
                        .frame(height: 0.5)

                    Text(action.detail)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.82))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    if !action.takeawayKeywords.isEmpty || action.takeawayOrderNote != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            if !action.takeawayKeywords.isEmpty {
                                FlowLayout(spacing: 6, lineSpacing: 6) {
                                    ForEach(Array(action.takeawayKeywords.prefix(3)), id: \.self) { kw in
                                        Text(kw)
                                            .font(.system(size: 12, weight: .regular))
                                            .foregroundStyle(AuraTheme.primaryText.opacity(0.85))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Color.white.opacity(0.60), in: Capsule())
                                    }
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
                                            .font(.system(size: 11, weight: .medium))
                                        Text(copiedNote ? "已复制备注" : "复制备注：\(orderNote)")
                                            .font(.system(size: 12, weight: .medium))
                                    }
                                    .foregroundStyle(copiedNote ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.84))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.65), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text(action.whyNote)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        Button {
                            HapticFeedback.impact(.light)
                            onSwap()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 11, weight: .medium))
                                Text("换一件")
                                    .font(.system(size: 13, weight: .regular))
                            }
                            .foregroundStyle(AuraTheme.secondaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("换一件当下建议")

                        Spacer()

                        Button {
                            HapticFeedback.impact(.medium)
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                                onMarkDone()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if isDone {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                Text(isDone ? "已找回" : "做了这件")
                                    .font(.system(size: 13, weight: .medium))
                            }
                            .foregroundStyle(isDone ? AuraTheme.sageGreen : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                isDone ? AuraTheme.sageGreen.opacity(0.14) : AuraTheme.primaryText.opacity(0.86),
                                in: Capsule()
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
                .padding(.top, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraFrostedCard(cornerRadius: 22)
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    let vibe = AuraBalanceEngine.computeVibeSnapshot(profile: profiles.first, snapshot: snapshots.first!)
    let action = AuraBalanceEngine.pickMicroBalanceAction(for: vibe, profile: profiles.first, snapshot: snapshots.first!)

    return ZStack {
        AuraFieldPalette.daylightBackground.ignoresSafeArea()
        NowFocusCardView(action: action, isDone: false, onMarkDone: {}, onSwap: {})
            .padding()
    }
    .environment(\.colorScheme, .light)
}
