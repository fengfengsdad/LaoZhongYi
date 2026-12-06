import SwiftData
import SwiftUI
import UIKit

struct NowFocusCardView: View {
    let action: MicroBalanceAction
    let auraTint: Color
    let isDone: Bool
    @Binding var isExpanded: Bool
    let onMarkDone: () -> Void
    let onSwap: () -> Void

    @State private var showDetailSpace: Bool = false
    @State private var showDetailContent: Bool = false
    @State private var expandTask: Task<Void, Never>?
    @State private var copiedNote: Bool = false

    var body: some View {
        VStack(spacing: 12) {
            // 极短居中淡墨丝分隔（方案 A：无底色、无胶囊外壳的东方留白诗签）
            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.15))
                .frame(width: 24, height: 0.5)
                .padding(.top, 2)

            Button {
                toggleExpanded()
            } label: {
                HStack(spacing: 6) {
                    if isDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(AuraTheme.sageGreen)
                    } else {
                        Text("宜")
                            .font(.system(size: 12, weight: .medium, design: .serif))
                            .foregroundStyle(auraTint)
                        Text("·")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.55))
                    }

                    Text(action.title)
                        .font(.system(size: 14, weight: .regular, design: .serif))
                        .foregroundStyle(isDone ? AuraTheme.secondaryText : AuraTheme.primaryText.opacity(0.84))
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(AuraTheme.secondaryText.opacity(0.45))
                        .rotationEffect(.degrees(showDetailSpace ? 180 : 0))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("宜，\(action.title)，\(showDetailSpace ? "收起详情" : "展开做法")")

            if showDetailSpace {
                editorialNotePanel
                    .opacity(showDetailContent ? 1 : 0)
                    .scaleEffect(showDetailContent ? 1.0 : 0.97, anchor: .top)
                    .transition(.identity)
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: isExpanded) { _, newValue in
            animateDetail(to: newValue)
        }
        .onDisappear {
            expandTask?.cancel()
        }
    }

    // MARK: - 展开后的东方宣纸小笺（去内部胶囊与实心黑按钮）

    private var editorialNotePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(action.detail)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            if !action.takeawayKeywords.isEmpty || action.takeawayOrderNote != nil {
                VStack(alignment: .leading, spacing: 6) {
                    if !action.takeawayKeywords.isEmpty {
                        Text("参考 · \(Array(action.takeawayKeywords.prefix(3)).joined(separator: " / "))")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AuraTheme.primaryText.opacity(0.70))
                            .fixedSize(horizontal: false, vertical: true)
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
                                    .font(.system(size: 10, weight: .medium))
                                Text(copiedNote ? "已复制外卖备注" : "复制备注 · \(orderNote)")
                                    .font(.system(size: 12, weight: .regular))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(copiedNote ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.68))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("— \(action.whyNote)")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.88))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            HStack(spacing: 12) {
                Button {
                    HapticFeedback.impact(.light)
                    onSwap()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .light))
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
                    HStack(spacing: 5) {
                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 13, weight: .light))
                        Text(isDone ? "已找回" : "做了这件")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(isDone ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.84))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .auraEditorialNote(cornerRadius: 22)
    }

    private func toggleExpanded() {
        HapticFeedback.impact(.light)
        isExpanded.toggle()
    }

    private func animateDetail(to expanded: Bool) {
        expandTask?.cancel()
        if expanded {
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.36)) {
                showDetailSpace = true
            }
            expandTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(115))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.32)) {
                    showDetailContent = true
                }
            }
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                showDetailContent = false
            }
            expandTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                withAnimation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.30)) {
                    showDetailSpace = false
                }
            }
        }
    }
}

private struct NowFocusPreviewHarness: View {
    let action: MicroBalanceAction
    let auraTint: Color
    @State private var isExpanded = false
    @State private var isDone = false

    var body: some View {
        ZStack {
            AuraFieldPalette.daylightBackground.ignoresSafeArea()
            NowFocusCardView(
                action: action,
                auraTint: auraTint,
                isDone: isDone,
                isExpanded: $isExpanded,
                onMarkDone: { isDone.toggle() },
                onSwap: {}
            )
            .padding()
        }
        .environment(\.colorScheme, .light)
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
    let vibe = AuraBalanceEngine.computeVibeSnapshot(profile: profiles.first, snapshot: snapshots.first!)
    let action = AuraBalanceEngine.pickMicroBalanceAction(for: vibe, profile: profiles.first, snapshot: snapshots.first!)

    return NowFocusPreviewHarness(
        action: action,
        auraTint: AuraFieldPalette.daylightAccentColor(thermal: vibe.thermal)
    )
}
