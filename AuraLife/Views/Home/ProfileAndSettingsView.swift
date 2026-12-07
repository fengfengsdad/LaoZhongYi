import SwiftData
import SwiftUI
import UIKit

/// 「我的」页面（规范见 docs/05-profile-and-settings.md）：
/// 与「此刻 / 调养」同源的晴空天幕与透雾宣纸手札——展示白话个人底色与约束、感知与深度工具入口、AI 配置，以及重设初始气韵入口。
struct ProfileAndSettingsView: View {
    @AppStorage("auralife.onboarding.completed") private var hasCompletedOnboarding: Bool = true
    @AppStorage("auralife.feature.phaseFollowUpEnabled") private var isPhaseFollowUpEnabled: Bool = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @Query private var profiles: [UserConstitutionProfile]
    @Query(sort: \DailyContextSnapshot.date, order: .forward) private var snapshots: [DailyContextSnapshot]

    @State private var isShowingProfileEditor: Bool = false
    @State private var isShowingNotifications: Bool = false
    @State private var isShowingAISettings: Bool = false
    @State private var isShowingAILogs: Bool = false
    @State private var captureMode: DiagnosticCaptureMode = .tongue
    @State private var isShowingTongueCapture: Bool = false
    @State private var isAILiveConfigured: Bool = AIConfiguration.load().hasValidKey
    @State private var isNotificationsEnabled: Bool = NotificationPreferences.load().isEnabled
    @State private var isLocationAuthorized: Bool = WeatherContextService.shared.isLocationAuthorized
    @State private var isLocationDenied: Bool = WeatherContextService.shared.isLocationDenied
    @State private var isSyncingLocation: Bool = false
    @State private var toastMessage: String?

    private var activeProfile: UserConstitutionProfile? {
        profiles.first
    }

    private var todaySnapshot: DailyContextSnapshot? {
        let startOfToday = Calendar.current.startOfDay(for: .now)
        return snapshots.first(where: { Calendar.current.startOfDay(for: $0.date) >= startOfToday }) ?? snapshots.first
    }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [
                    Color(red: 0.878, green: 0.922, blue: 0.955),
                    Color(red: 0.952, green: 0.948, blue: 0.930),
                    AuraFieldPalette.daylightBackground
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    editorialHeader

                    if let profile = activeProfile {
                        profileOverviewNote(profile)
                    }

                    sensingAndToolsNote
                    aiEngineNote
                    rebuildLink
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 36)
            }

            if let toastMessage {
                Text(toastMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onAppear {
            isAILiveConfigured = AIConfiguration.load().hasValidKey
            isNotificationsEnabled = NotificationPreferences.load().isEnabled
            syncLocationState()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            syncLocationState()
        }
        .sheet(isPresented: $isShowingProfileEditor) {
            if let profile = activeProfile {
                ProfileSheetView(profile: profile) {
                    if let snapshot = todaySnapshot {
                        let refreshed = RegimenCoordinator.refreshUncompletedCardsForProfileChange(
                            profile: profile,
                            todaySnapshot: snapshot,
                            in: modelContext
                        )
                        Task {
                            _ = await GentleNotificationService.shared.syncNotifications(for: snapshots)
                        }
                        showToast(refreshed > 0 ? "已按最新约束刷新 \(refreshed) 项今日安排" : "已保存最新底色与约束")
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingNotifications) {
            NotificationSettingsSheet(
                snapshots: snapshots,
                onPreferencesChanged: {
                    isNotificationsEnabled = NotificationPreferences.load().isEnabled
                    return await GentleNotificationService.shared.syncNotifications(for: snapshots)
                }
            )
        }
        .sheet(isPresented: $isShowingAISettings) {
            AISettingsSheet {
                isAILiveConfigured = AIConfiguration.load().hasValidKey
                showToast(isAILiveConfigured ? "已切换至云端模型" : "当前使用离线引擎")
            }
        }
        .sheet(isPresented: $isShowingAILogs) {
            AILogSheet()
        }
        .sheet(isPresented: $isShowingTongueCapture) {
            TongueCaptureSheet(mode: captureMode) { _, quality in
                let label = captureMode == .tongue ? "舌象" : "面色"
                showToast("\(label)光线评估：\(quality.isWarning ? "偏暗，建议移步自然光下重拍" : "自然光清晰")")
            }
        }
        .environment(\.colorScheme, .light)
        .toolbarColorScheme(.light, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(AuraFieldPalette.daylightBackground.opacity(0.88), for: .tabBar)
    }

    // MARK: - Editorial Header

    private var editorialHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("个人底色与偏好")
                .font(.system(size: 11, weight: .regular))
                .tracking(2.0)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.82))

            Text("我的")
                .font(.system(size: 23, weight: .semibold, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
    }

    // MARK: - Note 1: 我的气韵底色与边界

    private func profileOverviewNote(_ profile: UserConstitutionProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("当前底色")
                    .font(.system(size: 12, weight: .regular))
                    .tracking(1.0)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                Text(plainBaselineSummary(for: profile))
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
                    .fixedSize(horizontal: false, vertical: true)

                if let metricsText = explicitBodyMetricsSummary(for: profile) {
                    Text(metricsText)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            }

            hairline

            VStack(alignment: .leading, spacing: 10) {
                boundaryRow(label: "日常就餐", value: profile.diningEnvironment)

                if !profile.dietaryPreferences.isEmpty {
                    boundaryRow(
                        label: "绝对忌口",
                        value: profile.dietaryPreferences.joined(separator: " · ")
                    )
                }

                if !profile.healthSafetyFlags.isEmpty {
                    boundaryRow(
                        label: "特别留意",
                        value: profile.healthSafetyFlags.joined(separator: " · "),
                        accentDot: AuraTheme.warmGinger.opacity(0.85)
                    )
                }

                if !profile.customSymptoms.isEmpty {
                    boundaryRow(
                        label: "细微体感",
                        value: profile.customSymptoms.joined(separator: " · ")
                    )
                }
            }

            hairline

            HStack {
                Spacer()
                Button {
                    HapticFeedback.impact(.light)
                    isShowingProfileEditor = true
                } label: {
                    HStack(spacing: 3) {
                        Text("补充资料、忌口或导入报告")
                            .font(.system(size: 13, weight: .medium))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.86))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .auraEditorialNote(cornerRadius: 22)
    }

    private func plainBaselineSummary(for profile: UserConstitutionProfile) -> String {
        let joined = profile.constitutionTags.joined(separator: " ")
        var phrases: [String] = []
        if joined.contains("寒") || joined.contains("阳虚") {
            phrases.append("偏凉底色")
        } else if joined.contains("热") || joined.contains("阴虚") {
            phrases.append("偏暖底色")
        }
        if joined.contains("痰湿") || joined.contains("湿") || joined.contains("沉") {
            phrases.append("容易发沉")
        }
        if joined.contains("气虚") || joined.contains("虚") {
            phrases.append("偏喜蓄能")
        }
        if phrases.isEmpty {
            return "平和清透底色"
        }
        return phrases.joined(separator: " · ")
    }

    private func explicitBodyMetricsSummary(for profile: UserConstitutionProfile) -> String? {
        var parts: [String] = []
        if profile.gender != "未设置" {
            parts.append(profile.gender)
        }
        if profile.ageRange != "未设置" {
            parts.append(profile.ageRange)
        }
        let hasCustomHeightOrWeight = abs(profile.heightCM - 170.0) > 0.2
            || abs(profile.weightKG - 65.0) > 0.2
            || abs(profile.targetWeightKG - 65.0) > 0.2
        if hasCustomHeightOrWeight {
            parts.append(String(format: "%.0fcm · %.1fkg → 目标 %.1fkg", profile.heightCM, profile.weightKG, profile.targetWeightKG))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func boundaryRow(label: String, value: String, accentDot: Color? = nil) -> some View {
        HStack(alignment: .top, spacing: 10) {
            HStack(spacing: 5) {
                if let accentDot {
                    Circle()
                        .fill(accentDot)
                        .frame(width: 5, height: 5)
                }
                Text(label)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }
            .frame(width: 68, alignment: .leading)

            Text(value)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                .lineSpacing(2.5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Note 2: 感知与深度工具

    private var sensingAndToolsNote: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("感知与深度工具")
                .font(.system(size: 12, weight: .regular))
                .tracking(1.0)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))
                .padding(.bottom, 10)

            editorialRowButton(
                icon: isLocationDenied ? "location.slash" : "location",
                title: "位置自动感知",
                subtitle: locationRowSubtitle
            ) {
                handleLocationRowTap()
            }

            hairline

            editorialRowButton(
                icon: isNotificationsEnabled ? "bell.badge" : "bell",
                title: "顺时温和提醒",
                subtitle: isNotificationsEnabled ? "已开启 · 仅温柔提醒关键节点" : "未开启 · 按需设定"
            ) {
                isShowingNotifications = true
            }

            hairline

            editorialRowButton(
                icon: "camera.viewfinder",
                title: "自然光拍舌象",
                subtitle: "校验自然光照度，辅助观察舌苔变化"
            ) {
                captureMode = .tongue
                isShowingTongueCapture = true
            }

            hairline

            editorialRowButton(
                icon: "face.smiling",
                title: "自然光素颜面色",
                subtitle: "轻检光线照度与面部光泽"
            ) {
                captureMode = .face
                isShowingTongueCapture = true
            }

            hairline

            Toggle(isOn: $isPhaseFollowUpEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 14, weight: .light))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.56))
                        .frame(width: 20, alignment: .center)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("首页阶段复盘提示")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(AuraTheme.primaryText.opacity(0.90))
                        Text("开启后，阶段节点会在首页轻声提醒")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                    }
                }
            }
            .tint(AuraTheme.sageGreen)
            .padding(.top, 11)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .auraEditorialNote(cornerRadius: 22)
    }

    // MARK: - Note 3: AI 引擎与偏好

    private var aiEngineNote: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("AI 与运行诊断")
                .font(.system(size: 12, weight: .regular))
                .tracking(1.0)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))
                .padding(.bottom, 10)

            editorialRowButton(
                icon: isAILiveConfigured ? "sparkles" : "cpu",
                title: "AI 动态引擎",
                subtitle: isAILiveConfigured ? "已连接云端模型" : "当前使用本地离线引擎（可配置 Key）"
            ) {
                isShowingAISettings = true
            }

            hairline

            editorialRowButton(
                icon: "terminal",
                title: "请求诊断日志",
                subtitle: "查看生成记录与连接状态"
            ) {
                isShowingAILogs = true
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .auraEditorialNote(cornerRadius: 22)
    }

    // MARK: - Bottom Reset Link

    private var rebuildLink: some View {
        Button {
            HapticFeedback.impact(.light)
            hasCompletedOnboarding = false
        } label: {
            Text("重新设定初始气韵")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.82))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private var hairline: some View {
        Rectangle()
            .fill(AuraTheme.primaryText.opacity(0.06))
            .frame(height: 0.5)
    }

    private func editorialRowButton(
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            HapticFeedback.impact(.light)
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.56))
                    .frame(width: 20, alignment: .center)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.90))
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.55))
            }
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var locationRowSubtitle: String {
        if isSyncingLocation {
            return "正在同步所在城市天时…"
        }
        if isLocationAuthorized {
            let city = todaySnapshot?.city ?? "当前位置"
            return "已开启 · 跟随 \(city) 自动同步天时"
        }
        if isLocationDenied {
            return "未开启 · 前往系统设置允许定位"
        }
        return "未授权 · 开启后随所在城市同步天时"
    }

    private func syncLocationState() {
        isLocationAuthorized = WeatherContextService.shared.isLocationAuthorized
        isLocationDenied = WeatherContextService.shared.isLocationDenied
    }

    private func handleLocationRowTap() {
        if isLocationDenied {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
            return
        }
        guard !isSyncingLocation else { return }
        Task {
            isSyncingLocation = true
            defer {
                isSyncingLocation = false
                syncLocationState()
            }
            if let message = await refreshWeather() {
                showToast(message)
            } else {
                showToast(WeatherContextService.shared.isLocationDenied ? "系统定位未开启，请在设置中允许" : "暂时未能获取实时天气")
            }
        }
    }

    private func refreshWeather() async -> String? {
        guard let weather = await WeatherContextService.shared.fetchCurrentWeather() else { return nil }
        for snap in snapshots {
            snap.city = weather.city
            snap.weatherTempC = weather.tempC
            snap.weatherApparentTempC = weather.apparentTempC
            snap.weatherCondition = weather.condition
            snap.weatherHumidity = weather.humidityPercent
            snap.weatherDewPointC = weather.dewPointC
            snap.weatherPressureHpa = weather.pressureHpa
            snap.weatherTempDelta24hC = weather.tempDelta24hC
            snap.weatherWindSpeedKmh = weather.windSpeedKmh
            snap.weatherSource = weather.source
            snap.solarTermName = SolarTermCalculator.term(for: snap.date).name
        }
        try? modelContext.save()
        return "已同步 \(weather.city) \(Int(weather.tempC.rounded()))°C \(weather.condition)"
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.22)) {
            toastMessage = text
        }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.22)) {
                    if toastMessage == text { toastMessage = nil }
                }
            }
        }
    }
}

#Preview {
    ProfileAndSettingsView()
        .modelContainer(PreviewSupport.makeContainer())
}
