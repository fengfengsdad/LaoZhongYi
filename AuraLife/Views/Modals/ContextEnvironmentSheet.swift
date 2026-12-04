import SwiftData
import SwiftUI

struct ContextEnvironmentSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var snapshot: DailyContextSnapshot
    var profile: UserConstitutionProfile?
    let onRefreshWeather: () async -> String?
    let onApplyWeatherToPlan: () -> Void

    @State private var isRefreshingWeather = false
    @State private var statusMessage: String?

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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    weatherSection
                    solarTermSection
                    presetSimulationSection
                }
                .padding(16)
            }
            .background(AuraTheme.canvasBackground.ignoresSafeArea())
            .navigationTitle("气象与节气感知")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(AuraTheme.sageGreen)
                }
            }
        }
    }

    private var weatherSection: some View {
        let swimOK = LocalContextPlanner.isOutdoorSwimmingSuitable(
            tempC: snapshot.weatherTempC,
            condition: snapshot.weatherCondition,
            windSpeedKmh: snapshot.weatherWindSpeedKmh,
            isAcuteRecovery: snapshot.isAcuteRecovery
        )

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("实时气象上下文", systemImage: "cloud.sun.fill")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)

                Spacer()

                Text(snapshot.weatherSource)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AuraTheme.subtleSurface, in: Capsule())
            }

            HStack(alignment: .lastTextBaseline, spacing: 12) {
                Text("\(Int(snapshot.weatherTempC.rounded()))°C")
                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                    .foregroundStyle(AuraTheme.primaryText)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(snapshot.city) · \(snapshot.weatherCondition)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.primaryText)
                    Text("体感 \(Int(snapshot.weatherApparentTempC.rounded()))°C · 湿度 \(Int(snapshot.weatherHumidity.rounded()))% · 气压 \(Int(snapshot.weatherPressureHpa.rounded()))hPa")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.secondaryText)
                }

                Spacer()
            }

            HStack(spacing: 6) {
                Image(systemName: swimOK ? "figure.pool.swim" : "house.fill")
                    .font(.caption)
                    .foregroundStyle(swimOK ? AuraTheme.sageGreen : AuraTheme.warmGinger)
                Text(
                    swimOK
                    ? "当前气候适宜室外游泳，可放宽室外有氧限制"
                    : "当前气候或恢复阶段不宜下水，将自动切为居家温和导引"
                )
                .font(.caption)
                .foregroundStyle(AuraTheme.primaryText.opacity(0.85))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 10) {
                Button {
                    Task {
                        isRefreshingWeather = true
                        defer { isRefreshingWeather = false }
                        if let summary = await onRefreshWeather() {
                            statusMessage = summary
                        } else {
                            statusMessage = "未获取到在线气象数据，可使用下方场景预设测试。"
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isRefreshingWeather {
                            ProgressView().controlSize(.mini).tint(.white)
                        } else {
                            Image(systemName: "location.fill")
                        }
                        Text(isRefreshingWeather ? "获取中…" : "拉取定位天气")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(AuraTheme.sageGreen, in: Capsule())
                }
                .disabled(isRefreshingWeather)

                Button {
                    dismiss()
                    onApplyWeatherToPlan()
                } label: {
                    Text("按天气重排今日")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.warmGinger)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AuraTheme.warmGinger.opacity(0.14), in: Capsule())
                }
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private var solarTermSection: some View {
        let term = snapshot.resolvedSolarTerm

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("二十四节气顺时提示", systemImage: "leaf.fill")
                    .font(.headline)
                    .foregroundStyle(AuraTheme.primaryText)
                Spacer()
                Text(term.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuraTheme.sageGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(AuraTheme.sageGreen.opacity(0.13), in: Capsule())
            }

            Text(term.guidance)
                .font(.subheadline)
                .foregroundStyle(AuraTheme.secondaryText)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }

    private var presetSimulationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("气候场景快速验证")
                .font(.headline)
                .foregroundStyle(AuraTheme.primaryText)

            Text("切换不同城市气候后点击「按天气重排今日」，可直观验证低温/大风/高湿下运动与祛湿方案的动态联动。")
                .font(.caption)
                .foregroundStyle(AuraTheme.secondaryText)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(presets) { preset in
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
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AuraTheme.primaryText)
                            Text("湿度 \(Int(preset.humidity))% · 风速 \(Int(preset.windKmh))km/h")
                                .font(.caption2)
                                .foregroundStyle(AuraTheme.secondaryText)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AuraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(AuraTheme.sageGreen)
            }
        }
        .padding(16)
        .background(AuraTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AuraTheme.hairline, lineWidth: 1))
    }
}

#Preview {
    let container = PreviewSupport.makeContainer()
    let snapshots = (try? container.mainContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
    let profiles = (try? container.mainContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []

    return ContextEnvironmentSheet(
        snapshot: snapshots.first!,
        profile: profiles.first,
        onRefreshWeather: { "已更新深圳 24°C 晴" },
        onApplyWeatherToPlan: {}
    )
}
