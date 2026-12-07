import SwiftUI
import UIKit

/// AI 请求诊断日志抽屉（透雾宣纸手札 + 无硬边框条目）。
struct AILogSheet: View {
    @Environment(\.dismiss) private var dismiss
    private var store = AILogStore.shared

    @State private var copiedToast: Bool = false

    private let errorAccent = Color(red: 0.76, green: 0.22, blue: 0.20)

    var body: some View {
        VStack(spacing: 0) {
            topHeader
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 12)

            if store.entries.isEmpty {
                Spacer()
                emptyStateCard
                    .padding(.horizontal, 24)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(store.entries) { entry in
                                logRow(entry)
                                    .id(entry.id)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 4)
                        .padding(.bottom, 28)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .onChange(of: store.entries.count) { _, _ in
                        if let lastID = store.entries.last?.id {
                            withAnimation(.easeOut(duration: 0.15)) {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .presentationDetents([.large])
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
                Text("请求诊断日志")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("共 \(store.entries.count) 条记录")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Spacer(minLength: 6)

            if !store.entries.isEmpty {
                Button {
                    UIPasteboard.general.string = store.exportText()
                    HapticFeedback.impact(.light)
                    copiedToast = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copiedToast = false
                    }
                } label: {
                    Text(copiedToast ? "已复制" : "复制")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(copiedToast ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.82))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.64), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    HapticFeedback.impact(.light)
                    store.clear()
                } label: {
                    Text("清空")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.55), in: Capsule())
                }
                .buttonStyle(.plain)
            }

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

    // MARK: - Empty State

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.48))

            Text("暂无 AI 请求日志")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            Text("发问、生成 3 日参考或换一条建议后，这里会记录请求地址、状态与分段流输出。")
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Log Row

    private func logRow(_ entry: AILogEntry) -> some View {
        let levelColor = color(for: entry.level)

        return HStack(alignment: .top, spacing: 0) {
            if entry.level == .error {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(errorAccent)
                    .frame(width: 2.5)
                    .padding(.vertical, 2)
                    .padding(.trailing, 10)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(entry.level.rawValue)
                        .font(.caption2.monospaced().weight(.semibold))
                        .foregroundStyle(levelColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(levelColor.opacity(0.12), in: Capsule())

                    Text(entry.category)
                        .font(.caption2.monospaced().weight(.medium))
                        .foregroundStyle(AuraTheme.secondaryText)

                    Spacer()

                    Text(entry.timestamp.formatted(.dateTime.hour().minute().second()))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AuraTheme.secondaryText)
                }

                Text(entry.message)
                    .font(.caption.monospaced())
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 16)
    }

    private func color(for level: AILogLevel) -> Color {
        switch level {
        case .debug:
            return AuraTheme.inkSlate
        case .info:
            return AuraTheme.sageGreen
        case .warning:
            return AuraTheme.warmGinger
        case .error:
            return errorAccent
        }
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            AILogSheet()
        }
}
