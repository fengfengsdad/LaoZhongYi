import SwiftUI

/// AI 动态引擎配置抽屉（透雾宣纸手札 + 无边框控件 + 墨炭选择与保存）。
struct AISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var config: AIConfiguration = AIConfiguration.load()
    @State private var showAPIKey: Bool = false
    @State private var statusBanner: String?
    @State private var isTestingConnection: Bool = false
    @State private var testResultMessage: String?
    @State private var testResultIsError: Bool = false
    @State private var isShowingLogs: Bool = false

    let onConfigurationUpdated: () -> Void

    private let errorAccent = Color(red: 0.76, green: 0.22, blue: 0.20)

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                engineStatusCard
                providerPickerCard
                endpointAndKeyCard
                proxySettingsCard
                diagnosticsCard
                streamingInfoCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color.white.opacity(0.46))
        }
        .environment(\.colorScheme, .light)
        .sheet(isPresented: $isShowingLogs) {
            AILogSheet()
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("AI 动态引擎")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("支持云端大模型或离线规划")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            Spacer(minLength: 6)

            Button {
                config.save()
                HapticFeedback.notify(.success)
                onConfigurationUpdated()
                dismiss()
            } label: {
                Text("保存")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
            }
            .buttonStyle(.plain)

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
        .padding(.top, 4)
    }

    // MARK: - Engine Status Card

    private var engineStatusCard: some View {
        let isLive = config.hasValidKey

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: isLive ? "sparkles" : "cpu")
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.60))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isLive ? AuraTheme.sageGreen : AuraTheme.secondaryText.opacity(0.45))
                        .frame(width: 6, height: 6)
                    Text(isLive ? "云端引擎已就绪" : "当前使用离线引擎（未填写 API Key）")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AuraTheme.primaryText)
                }

                Text(
                    isLive
                    ? "使用 \(config.provider.displayName)（\(config.model)）结构化生成每日建议。"
                    : "未填写 Key 时仍可完整体验此刻提问、3 日参考与饮食平衡指南。"
                )
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Provider Selector

    private var providerPickerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("模型服务商")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            HStack(spacing: 8) {
                ForEach(AIProvider.allCases) { provider in
                    let isSelected = config.provider == provider
                    Button {
                        guard config.provider != provider else { return }
                        HapticFeedback.impact(.light)
                        config.provider = provider
                        let savedForProvider = KeychainHelper.read(account: provider.keychainAccount)
                        config.apiKey = savedForProvider
                        config.baseURL = UserDefaults.standard.string(forKey: "auralife.ai.baseURL.\(provider.rawValue)")
                            ?? provider.defaultBaseURL
                        config.model = UserDefaults.standard.string(forKey: "auralife.ai.model.\(provider.rawValue)")
                            ?? provider.defaultModel
                    } label: {
                        Text(provider.displayName)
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
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Endpoint & Key Card

    private var endpointAndKeyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("接口与密钥（Keychain 安全存储）")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Button {
                    config.baseURL = config.provider.defaultBaseURL
                    config.model = config.provider.defaultModel
                    statusBanner = "已重置为 \(config.provider.displayName) 默认地址与模型"
                } label: {
                    Text("恢复默认")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Base URL")
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                TextField(config.provider.defaultBaseURL, text: $config.baseURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("模型名称 (Model)")
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                TextField(config.provider.defaultModel, text: $config.model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("API Key")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                    Spacer()
                    Button(showAPIKey ? "隐藏" : "显示") {
                        showAPIKey.toggle()
                    }
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .buttonStyle(.plain)
                }

                Group {
                    if showAPIKey {
                        TextField("sk-... / AIza...", text: $config.apiKey)
                    } else {
                        SecureField("sk-... / AIza...（留空则使用离线引擎）", text: $config.apiKey)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Toggle("启用 SSE 流式输出", isOn: $config.enableStreaming)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText)
                .tint(AuraTheme.sageGreen)

            if let statusBanner {
                Text(statusBanner)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.sageGreen)
            }

            Button {
                Task {
                    await runConnectionTest()
                }
            } label: {
                HStack(spacing: 8) {
                    if isTestingConnection {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: "bolt.horizontal")
                            .font(.system(size: 12, weight: .medium))
                    }
                    Text(isTestingConnection ? "正在测试连通性…" : "测试当前配置连通性")
                        .font(.system(size: 13.5, weight: .medium))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    AuraTheme.primaryText.opacity(config.hasValidKey ? 0.86 : 0.34),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .disabled(!config.hasValidKey || isTestingConnection)

            if let testResultMessage {
                Text(testResultMessage)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(testResultIsError ? errorAccent : AuraTheme.sageGreen)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Proxy Settings Card

    private var proxySettingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("启用 HTTP 代理（用于模拟器/局域网代理）", isOn: $config.enableProxy)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AuraTheme.primaryText)
                .tint(AuraTheme.sageGreen)

            if config.enableProxy {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("代理主机 (Host)")
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                        TextField("127.0.0.1", text: $config.proxyHost)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.asciiCapable)
                            .font(.system(size: 13.5, weight: .regular))
                            .foregroundStyle(AuraTheme.primaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("端口 (Port)")
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                        TextField("7890", text: $config.proxyPort)
                            .keyboardType(.numberPad)
                            .font(.system(size: 13.5, weight: .regular))
                            .foregroundStyle(AuraTheme.primaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .frame(width: 96)
                }

                HStack(alignment: .center, spacing: 8) {
                    Text("模拟器可直接填本机代理；真机请填局域网 IP。")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)

                    Spacer(minLength: 6)

                    Button {
                        config.proxyHost = "127.0.0.1"
                        config.proxyPort = "7890"
                    } label: {
                        Text("填入 127.0.0.1:7890")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.64), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("若直连云端超时，可开启此处代理或填写中转 Base URL。")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Diagnostics Row

    private var diagnosticsCard: some View {
        Button {
            HapticFeedback.impact(.light)
            isShowingLogs = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "terminal")
                    .font(.system(size: 15, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.58))
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text("查看 AI 请求诊断日志")
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundStyle(AuraTheme.primaryText)
                    Text("查看请求 URL、HTTP 状态、SSE 分片与报错详情")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(AuraTheme.secondaryText)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.65))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .contentShape(Rectangle())
            .auraEditorialNote(cornerRadius: 20)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Editorial Footer Note

    private var streamingInfoCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "shield.checkered")
                    .font(.system(size: 12, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.56))
                Text("三层决策守护 · 结构化输出")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
            }

            Text("1. 安全红线与突发不适最先响应。\n2. 忌口、气候与外食/居家场景严格对齐。\n3. 每条建议附简短大白话缘由，清楚不添负担。")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.42), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Connection Test

    private func runConnectionTest() async {
        isTestingConnection = true
        testResultMessage = nil
        defer { isTestingConnection = false }

        let snapshotConfig = config
        do {
            let result = try await AIService.shared.testConnection(config: snapshotConfig)
            testResultIsError = false
            testResultMessage = result
            HapticFeedback.notify(.success)
        } catch {
            testResultIsError = true
            testResultMessage = error.localizedDescription
            HapticFeedback.notify(.error)
        }
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            AISettingsSheet(onConfigurationUpdated: {})
        }
}
