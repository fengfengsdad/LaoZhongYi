import SwiftData
import SwiftUI

/// 天气与节气感知抽屉（透雾宣纸手札 + 自适应单阶梯高度 + 墨炭选择）。
struct ContextEnvironmentSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var snapshot: DailyContextSnapshot
    var profile: UserConstitutionProfile?
    let onRefreshWeather: () async -> String?
    let onApplyWeatherToPlan: () -> Void

    @State private var isRefreshingWeather = false
    @State private var statusMessage: String?
    @State private var measuredContentHeight: CGFloat = 520

    private struct WeatherPreset: Identifiable {
        let id = UUID()
        let city: String
        let tempC: Double
        let apparentTempC: Double
        let condition: String
        let humidity: Double
        let dewPointC: Double
        let pressureHpa: Double
        let tempDelta24hC: Double
        let windKmh: Double
    }

    private let presets: [WeatherPreset] = [
        WeatherPreset(city: "深圳", tempC: 23, apparentTempC: 23, condition: "晴", humidity: 44, dewPointC: 11, pressureHpa: 1016, tempDelta24hC: 0, windKmh: 8),
        WeatherPreset(city: "北京", tempC: 5, apparentTempC: 1, condition: "大风", humidity: 30, dewPointC: -9, pressureHpa: 1024, tempDelta24hC: -7, windKmh: 28),
        WeatherPreset(city: "成都", tempC: 15, apparentTempC: 14, condition: "小雨", humidity: 88, dewPointC: 13, pressureHpa: 1003, tempDelta24hC: -3, windKmh: 10),
        WeatherPreset(city: "上海", tempC: 30, apparentTempC: 34, condition: "多云", humidity: 84, dewPointC: 26, pressureHpa: 1004, tempDelta24hC: 3, windKmh: 10)
    ]

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + 24, 460), 680)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                weatherSection
                solarTermSection
                presetSimulationSection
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
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("天气与节气感知")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("\(snapshot.resolvedSolarTerm.name) · \(snapshot.city)")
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

    // MARK: - Weather Card

    private var weatherSection: some View {
        let swimOK = LocalContextPlanner.isOutdoorSwimmingSuitable(
            tempC: snapshot.weatherTempC,
            condition: snapshot.weatherCondition,
            windSpeedKmh: snapshot.weatherWindSpeedKmh,
            isAcuteRecovery: snapshot.isAcuteRecovery
        )

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    Text("\(Int(snapshot.weatherTempC.rounded()))°")
                        .font(.system(size: 38, weight: .light, design: .serif))
                        .foregroundStyle(AuraTheme.primaryText)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(snapshot.city) · \(snapshot.weatherCondition)")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AuraTheme.primaryText)
                        Text("体感 \(Int(snapshot.weatherApparentTempC.rounded()))°C · 湿度 \(Int(snapshot.weatherHumidity.rounded()))% · 气压 \(Int(snapshot.weatherPressureHpa.rounded()))hPa")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText)
                    }
                }

                Spacer()

                Text(snapshot.weatherSource)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.58), in: Capsule())
            }

            HStack(spacing: 8) {
                Image(systemName: swimOK ? "figure.pool.swim" : "house")
                    .font(.system(size: 12, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.58))
                Text(
                    swimOK
                    ? "今天气温宜人，适合室外畅游或舒展有氧"
                    : "按当下天气与身体节奏，今天更适合室内温和活动"
                )
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.52), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 10) {
                Button {
                    Task {
                        isRefreshingWeather = true
                        defer { isRefreshingWeather = false }
                        if let summary = await onRefreshWeather() {
                            statusMessage = summary
                        } else {
                            statusMessage = "未获取到在线气象数据，可用下方城市预设体验联动。"
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isRefreshingWeather {
                            ProgressView().controlSize(.mini).tint(.white)
                        } else {
                            Image(systemName: "location")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text(isRefreshingWeather ? "获取中…" : "拉取定位天气")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(AuraTheme.primaryText.opacity(0.86), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isRefreshingWeather)

                Button {
                    HapticFeedback.impact(.light)
                    dismiss()
                    onApplyWeatherToPlan()
                } label: {
                    Text("按天气刷新今日")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.64), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Solar Term Card

    private var solarTermSection: some View {
        let term = snapshot.resolvedSolarTerm

        return VStack(alignment: .leading, spacing: 8) {
            Text("二十四节气 · \(term.name)")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            Text(term.guidance)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 20)
    }

    // MARK: - Preset Simulation Card

    private var presetSimulationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("切换气候体验")
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText)

            Text("挑一座城市后点击「按天气刷新今日」，即可感受风寒湿热变化下的建议联动。")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(AuraTheme.secondaryText)
                .lineSpacing(3)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(presets) { preset in
                    let isSelected = snapshot.city == preset.city && snapshot.weatherSource == "场景模拟"
                    Button {
                        snapshot.city = preset.city
                        snapshot.weatherTempC = preset.tempC
                        snapshot.weatherApparentTempC = preset.apparentTempC
                        snapshot.weatherCondition = preset.condition
                        snapshot.weatherHumidity = preset.humidity
                        snapshot.weatherDewPointC = preset.dewPointC
                        snapshot.weatherPressureHpa = preset.pressureHpa
                        snapshot.weatherTempDelta24hC = preset.tempDelta24hC
                        snapshot.weatherWindSpeedKmh = preset.windKmh
                        snapshot.weatherSource = "场景模拟"
                        HapticFeedback.impact(.light)
                        statusMessage = "已切换为 \(preset.city) 体感\(Int(preset.apparentTempC))°C \(preset.condition)（气压 \(Int(preset.pressureHpa))hPa）"
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(preset.city) · \(Int(preset.tempC))°C \(preset.condition)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(isSelected ? .white : AuraTheme.primaryText)
                            Text("湿度 \(Int(preset.humidity))% · 风速 \(Int(preset.windKmh))km/h")
                                .font(.system(size: 11, weight: .regular))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.78) : AuraTheme.secondaryText)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.60),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.sageGreen)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .auraEditorialNote(cornerRadius: 20)
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []

    return Color.clear
        .sheet(isPresented: .constant(true)) {
            ContextEnvironmentSheet(
                snapshot: snapshots.first!,
                profile: profiles.first,
                onRefreshWeather: { "已更新深圳 24°C 晴" },
                onApplyWeatherToPlan: {}
            )
        }
}
