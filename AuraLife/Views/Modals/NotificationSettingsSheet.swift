import SwiftData
import SwiftUI
import UIKit
import UserNotifications

/// 顺时温和提醒设置抽屉（透雾宣纸手札 + 自适应单阶梯高度 + 墨炭选择）。
struct NotificationSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    let snapshots: [DailyContextSnapshot]
    let onPreferencesChanged: () async -> Int

    @State private var prefs = NotificationPreferences.load()
    @State private var authStatus: UNAuthorizationStatus = .notDetermined
    @State private var scheduledPreviews: [ScheduledReminderPreview] = []
    @State private var feedbackMessage: String?
    @State private var measuredContentHeight: CGFloat = 480

    private let leadOptions = [0, 10, 15]

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + 24, 440), 680)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                preferencesCard
                upcomingScheduleCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                if newHeight > 120 {
                    measuredContentHeight = newHeight
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(fittedDetentHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color.white.opacity(0.46))
        }
        .environment(\.colorScheme, .light)
        .task {
            await refreshState()
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("顺时温和提醒")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("只提醒未完成的节点，完成后自动撤销")
                    .font(.system(size: 12, weight: .regular))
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
    }

    // MARK: - Preferences Card

    private var preferencesCard: some View {
        let isAuthorized = authStatus == .authorized || authStatus == .provisional || authStatus == .ephemeral

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: prefs.isEnabled && isAuthorized ? "bell" : "bell.slash")
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.60))
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(statusTitle(isAuthorized: isAuthorized))
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(AuraTheme.primaryText)

                    Text("仅在关键顺时节点轻柔提醒，做完后会静默取消，避免多余打扰。")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .lineSpacing(3)
                }
            }

            if authStatus == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("前往系统设置开启通知权限")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.64), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            rowDivider

            Toggle("开启关键时段提醒", isOn: $prefs.isEnabled)
                .font(.system(size: 14.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .tint(AuraTheme.sageGreen)
                .onChange(of: prefs.isEnabled) { _, newValue in
                    Task {
                        if newValue {
                            let granted = await GentleNotificationService.shared.requestAuthorization()
                            if !granted {
                                prefs.isEnabled = false
                                feedbackMessage = "系统通知权限未授予，请在系统设置中允许通知。"
                            }
                        }
                        prefs.save()
                        let count = await onPreferencesChanged()
                        await refreshState()
                        if prefs.isEnabled {
                            feedbackMessage = "已同步 \(count) 条即将到来的顺时提醒"
                        }
                    }
                }

            VStack(alignment: .leading, spacing: 8) {
                Text("提醒提前量")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)

                HStack(spacing: 8) {
                    ForEach(leadOptions, id: \.self) { mins in
                        let isSelected = prefs.leadMinutes == mins
                        Button {
                            guard prefs.leadMinutes != mins else { return }
                            HapticFeedback.impact(.light)
                            prefs.leadMinutes = mins
                            prefs.save()
                            Task {
                                let count = await onPreferencesChanged()
                                await refreshState()
                                if prefs.isEnabled {
                                    feedbackMessage = "已按新提前量更新 \(count) 条提醒"
                                }
                            }
                        } label: {
                            Text(mins == 0 ? "准点提醒" : "提前 \(mins) 分钟")
                                .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                                .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.84))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.60),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                Task {
                    let firstUncompleted = snapshots.first?.sortedCards.first(where: { !$0.isCompleted })
                    let ok = await GentleNotificationService.shared.sendTestGentleNotification(for: firstUncompleted)
                    feedbackMessage = ok
                        ? "已调度测试提醒，3 秒后将在顶部弹出"
                        : "未能发送测试通知，请确认系统通知权限已开启。"
                    if ok {
                        HapticFeedback.notify(.success)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "paperplane")
                        .font(.system(size: 12, weight: .light))
                    Text("发送测试提醒（3 秒后弹出）")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
            }
            .buttonStyle(.plain)

            if let feedbackMessage {
                Text(feedbackMessage)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.sageGreen)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Upcoming Schedule Card

    private var upcomingScheduleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("即将到来的提醒")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text("\(scheduledPreviews.count) 条")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            if scheduledPreviews.isEmpty {
                Text("今日剩余时段暂无待提醒的未完成参考（可在「饮食参考 → 生成3日」排入明日提醒）。")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                let items = Array(scheduledPreviews.prefix(8))
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: item.category.systemImage)
                                .font(.system(size: 13, weight: .light))
                                .foregroundStyle(AuraTheme.primaryText.opacity(0.56))
                                .frame(width: 20)
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(item.title)
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundStyle(AuraTheme.primaryText)
                                    Spacer(minLength: 6)
                                    Text(item.fireDate.formatted(date: .abbreviated, time: .shortened))
                                        .font(.system(size: 11, weight: .regular).monospacedDigit())
                                        .foregroundStyle(AuraTheme.secondaryText)
                                }

                                Text(item.body)
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundStyle(AuraTheme.secondaryText)
                                    .lineLimit(2)
                            }
                        }
                        .padding(.vertical, 10)

                        if index < items.count - 1 {
                            rowDivider
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(AuraTheme.primaryText.opacity(0.06))
            .frame(height: 0.5)
    }

    private func statusTitle(isAuthorized: Bool) -> String {
        if !isAuthorized {
            return authStatus == .denied ? "系统通知已关闭" : "尚未开启系统通知授权"
        }
        return prefs.isEnabled ? "温和提醒已启用" : "已暂停顺时提醒"
    }

    private func refreshState() async {
        authStatus = await GentleNotificationService.shared.authorizationStatus()
        scheduledPreviews = GentleNotificationService.shared.buildPreviewSchedule(
            from: snapshots,
            preferences: prefs
        )
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []

    return Color.clear
        .sheet(isPresented: .constant(true)) {
            NotificationSettingsSheet(
                snapshots: snapshots,
                onPreferencesChanged: { 0 }
            )
        }
}
