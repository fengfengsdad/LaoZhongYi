import SwiftData
import SwiftUI
import UIKit

/// 今日天时手札（由首页左上角天时抬头点开）：
/// 删去开发期多城模拟、裸气压、数据源标签与硬编码场景，仅回答「今天的天气与节气 × 你的底色意味着什么」，底部保留极轻位置校准。
struct ContextEnvironmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @Bindable var snapshot: DailyContextSnapshot
    var profile: UserConstitutionProfile?
    let onRefreshWeather: () async -> String?

    @State private var isRefreshingWeather: Bool = false
    @State private var statusMessage: String?
    @State private var isLocationAuthorized: Bool = WeatherContextService.shared.isLocationAuthorized
    @State private var isLocationDenied: Bool = WeatherContextService.shared.isLocationDenied
    @State private var measuredContentHeight: CGFloat = 340

    private var fittedDetentHeight: CGFloat {
        min(max(measuredContentHeight + 24, 300), 560)
    }

    private var effectiveTemp: Double {
        snapshot.weatherApparentTempC != 0 ? snapshot.weatherApparentTempC : snapshot.weatherTempC
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                topHeader
                solarNoteCard
                locationFooter
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 22)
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
        .onAppear {
            syncLocationState()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            syncLocationState()
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        let term = snapshot.resolvedSolarTerm

        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("今日天时")
                    .font(.system(size: 18, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("\(snapshot.city) · \(Int(snapshot.weatherTempC.rounded()))°C \(snapshot.weatherCondition) · \(term.name)")
                    .font(.system(size: 12.5, weight: .regular))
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

    // MARK: - Unified Solar Note Card

    private var solarNoteCard: some View {
        let term = snapshot.resolvedSolarTerm
        let feel = climateFeelSummary
        let advice = personalizedAdvice

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: feel.symbol)
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.62))

                Text(feel.headline)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(advice.impactLine)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                Text(advice.careTip)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            VStack(alignment: .leading, spacing: 6) {
                Text("\(term.name) · 顺时小语")
                    .font(.system(size: 11.5, weight: .regular))
                    .tracking(0.8)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                Text(term.guidance)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.80))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .auraEditorialNote(cornerRadius: 22)
    }

    // MARK: - Ultra-Quiet Footer Location Line

    private var locationFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: isLocationDenied ? "location.slash" : "location")
                    .font(.system(size: 11, weight: .light))
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.8))

                Text(locationStatusText)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)

                Spacer(minLength: 8)

                if isLocationDenied {
                    Button {
                        HapticFeedback.impact(.light)
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("开启定位")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.62), in: Capsule())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        Task {
                            await triggerRefresh()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if isRefreshingWeather {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(AuraTheme.primaryText.opacity(0.7))
                            }
                            Text(isRefreshingWeather ? "更新中…" : (isLocationAuthorized ? "刷新" : "开启定位"))
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(AuraTheme.primaryText.opacity(0.82))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.58), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isRefreshingWeather)
                }
            }
            .padding(.horizontal, 4)

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(AuraTheme.sageGreen)
                    .padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var locationStatusText: String {
        if isLocationAuthorized {
            return "已自动跟随 \(snapshot.city)"
        }
        if isLocationDenied {
            return "未开启定位，当前按 \(snapshot.city) 推算"
        }
        return "当前按 \(snapshot.city) 推算"
    }

    private func syncLocationState() {
        isLocationAuthorized = WeatherContextService.shared.isLocationAuthorized
        isLocationDenied = WeatherContextService.shared.isLocationDenied
    }

    private func triggerRefresh() async {
        isRefreshingWeather = true
        defer {
            isRefreshingWeather = false
            syncLocationState()
        }
        HapticFeedback.impact(.light)
        if let summary = await onRefreshWeather() {
            statusMessage = summary
        } else {
            statusMessage = "暂时未能连接天气服务，稍后会自动重试。"
        }
    }

    // MARK: - Personalized Climate × Constitution Translation

    private var isLowPressure: Bool {
        snapshot.weatherPressureHpa > 800 && snapshot.weatherPressureHpa <= 1007.0
    }

    private var isHighHumidity: Bool {
        snapshot.weatherHumidity >= 76.0
            || snapshot.weatherDewPointC >= 20.0
            || snapshot.weatherCondition.contains("雨")
    }

    private var isColdOrSuddenDrop: Bool {
        snapshot.weatherTempDelta24hC <= -4.5
            || effectiveTemp <= 12.0
            || (effectiveTemp <= 16.0 && snapshot.weatherWindSpeedKmh >= 18.0)
    }

    private var isWarmOrMuggy: Bool {
        effectiveTemp >= 26.0 || (effectiveTemp >= 23.0 && snapshot.weatherHumidity >= 72.0)
    }

    private var climateFeelSummary: (symbol: String, headline: String) {
        let tempInt = Int(effectiveTemp.rounded())
        let humInt = Int(snapshot.weatherHumidity.rounded())

        if snapshot.weatherTempDelta24hC <= -4.5 {
            return ("wind", "骤冷降温 · 体感 \(tempInt)°C")
        }
        if effectiveTemp <= 12.0 || (effectiveTemp <= 16.0 && snapshot.weatherWindSpeedKmh >= 18.0) {
            return ("thermometer.snowflake", "偏冷有风 · 体感 \(tempInt)°C")
        }
        if isLowPressure && isHighHumidity {
            return ("cloud.rain", "低气压潮闷 · 湿度 \(humInt)%")
        }
        if isHighHumidity {
            return ("drop", "空气偏湿 · 湿度 \(humInt)%")
        }
        if effectiveTemp >= 28.0 {
            return ("sun.max", "气温偏热 · 体感 \(tempInt)°C")
        }
        if effectiveTemp >= 23.0 && snapshot.weatherHumidity <= 55.0 {
            return ("sun.horizon", "暖干清爽 · 湿度 \(humInt)%")
        }
        if snapshot.weatherHumidity <= 46.0 && snapshot.weatherCondition.contains("晴") {
            return ("sun.horizon", "天朗气清 · 湿度 \(humInt)%")
        }
        return ("cloud.sun", "温和舒适 · 体感 \(tempInt)°C")
    }

    private var personalizedAdvice: (impactLine: String, careTip: String) {
        let tagsText = (profile?.constitutionTags ?? []).joined(separator: " ")
        let safetyFlags = profile?.healthSafetyFlags ?? []
        let hasColdBase = tagsText.contains("阳虚") || tagsText.contains("寒")
        let hasWarmBase = tagsText.contains("湿热") || tagsText.contains("阴虚") || tagsText.contains("内热")
        let hasDampBase = tagsText.contains("痰湿") || tagsText.contains("湿")
        let hasQiBase = tagsText.contains("气虚")
        let isMenstrual = safetyFlags.contains { $0.contains("生理期") }
        let isAcute = snapshot.isAcuteRecovery

        if isColdOrSuddenDrop {
            if isMenstrual || hasColdBase {
                return (
                    "你底色本就偏凉，遇上今天风寒偏重，手脚和小腹更容易跟着发冷。",
                    "出门护好脖颈和脚踝，三餐吃热乎些，活动选室内轻舒展比迎风硬扛更舒服。"
                )
            }
            if isAcute {
                return (
                    "这两天身体正在缓一缓，天凉风大时最忌着凉消耗底气。",
                    "喝温热易消化的粥汤或温水，外出多搭一件防风外套，先把暖意护住。"
                )
            }
            return (
                "今天气温偏凉，寒风容易把刚攒起来的一点暖意吹散。",
                "正餐配一杯微温茶饮，户外活动前先热热身，避免出大汗后再吹冷风。"
            )
        }

        if isLowPressure || isHighHumidity {
            if hasDampBase {
                return (
                    "你底色原本容易积湿，气压偏低加上空气潮闷，下午会比平时更觉发沉犯困。",
                    "午晚选清爽少油的热菜，泡一杯微温陈皮或大麦茶，傍晚轻拉伸微出点汗会轻快不少。"
                )
            }
            if hasWarmBase {
                return (
                    "外界潮闷时，偏暖的底色容易攒出一点黏滞燥热，胃口也会跟着发懒。",
                    "少碰油腻甜品和冰镇饮品，温淡茶水少量多次喝，保持室内通风最舒服。"
                )
            }
            return (
                "今天空气偏湿发闷，身体的节奏也会自然慢半拍，偶尔发沉很正常。",
                "正餐七分饱、少吃生冷黏腻，午后起身慢走十来分钟就能把沉劲散掉。"
            )
        }

        if isWarmOrMuggy {
            if hasWarmBase {
                return (
                    "外界偏暖叠加上偏热的底色，今天更容易觉得口干或心里发燥。",
                    "避开辛辣和温燥大补，清淡时蔬配常温或微温淡茶，比猛灌冰饮更解渴。"
                )
            }
            if hasDampBase {
                return (
                    "暖湿天气里脾胃最怕贪凉，冰饮喝完一时爽快，过会儿反而更觉沉重。",
                    "选常温或微温饮品，正餐搭一点冬瓜、丝瓜或清炒青菜，吃得清爽少负担。"
                )
            }
            return (
                "今天体感偏暖，不必硬跟着日历节气大补温燥，顺着眼下温度来就好。",
                "饮食清润平调、随时小口补温水，户外活动尽量避开正午闷热时段。"
            )
        }

        if hasWarmBase {
            return (
                "今天天朗气清、空气偏干爽，偏暖的底色容易在午后觉得咽喉或皮肤微干。",
                "多吃些汁水足的温润蔬果，午后小口喝温水，不用刻意进补。"
            )
        }
        if hasColdBase {
            return (
                "今天气候晴朗温和，正好顺着日光把身上偏凉的底色慢慢晒暖一点。",
                "午后可以到窗边或户外慢走十来分钟，三餐温热平和就刚刚好。"
            )
        }
        if hasQiBase {
            return (
                "外界干爽平稳、没有多余风湿拉扯，今天很适合轻轻养一养精神底气。",
                "三餐规律温热，午间闭目缓十分钟，比靠咖啡硬撑更舒服。"
            )
        }
        return (
            "今天气候温和干爽，外界环境对身体几乎没有额外拉扯。",
            "顺着平时舒服的节奏吃喝作息就好，午后晒几分钟太阳会格外清透。"
        )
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
                onRefreshWeather: { "已同步深圳 23°C 晴" }
            )
        }
}
