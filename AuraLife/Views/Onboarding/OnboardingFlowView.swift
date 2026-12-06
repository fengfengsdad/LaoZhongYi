import SwiftData
import SwiftUI

/// 极简 3 屏首次进入体验（规范见 docs/02-onboarding.md）：
/// 第 1 屏唤醒气韵底色（实时共振背后晴空漫散气韵）→ 第 2 屏避坑边界 → 第 3 屏开启自动感知并直达首页。
struct OnboardingFlowView: View {
    @Environment(\.modelContext) private var modelContext

    let onCompleted: () -> Void

    // MARK: - Steps & Step-1 Choices

    private enum Step: Int, CaseIterable {
        case welcome = 0
        case auraBaseline = 1
        case boundaries = 2
        case sensing = 3

        static let progressSteps: [Step] = [.auraBaseline, .boundaries, .sensing]

        var progressIndex: Int? {
            switch self {
            case .welcome: return nil
            case .auraBaseline: return 0
            case .boundaries: return 1
            case .sensing: return 2
            }
        }

        var heading: String {
            switch self {
            case .welcome: return ""
            case .auraBaseline: return "先唤醒你的气韵底色"
            case .boundaries: return "守住你的饮食与安全边界"
            case .sensing: return "让它自动感应天时与节律"
            }
        }

        var caption: String {
            switch self {
            case .welcome: return ""
            case .auraBaseline: return "选三下日常体感，背后的天色会当场跟着变。"
            case .boundaries: return "没有的情况可直接跳过，只为之后给建议不踩坑。"
            case .sensing: return "不用打卡也不需要手表，一切都会自然流动。"
            }
        }
    }

    private enum ThermalChoice: String, CaseIterable, Identifiable {
        case cool = "容易手脚凉"
        case neutral = "不太挑温度"
        case warm = "容易燥热爱喝冰"

        var id: String { rawValue }

        var previewThermal: Double {
            switch self {
            case .cool: return -0.68
            case .neutral: return 0.0
            case .warm: return 0.68
            }
        }
    }

    private enum ClarityChoice: String, CaseIterable, Identifiable {
        case clear = "整体挺轻快"
        case heavy = "午后或阴雨容易发沉"

        var id: String { rawValue }

        var previewClarity: Double {
            switch self {
            case .clear: return 0.88
            case .heavy: return 0.22
            }
        }
    }

    private enum VitalityChoice: String, CaseIterable, Identifiable {
        case full = "挺够用的"
        case recharging = "有点乏，想攒攒劲"

        var id: String { rawValue }

        var previewVitality: Double {
            switch self {
            case .full: return 0.86
            case .recharging: return 0.34
            }
        }
    }

    private struct DiningOption: Identifiable {
        let title: String
        let storedValue: String
        let icon: String
        var id: String { storedValue }
    }

    private static let dietAvoidPresets = ["忌海鲜", "忌奶制品", "忌辣", "素食", "不吃牛羊"]
    private static let diningOptions: [DiningOption] = [
        DiningOption(title: "点外卖", storedValue: "外卖", icon: "bag.fill"),
        DiningOption(title: "公司食堂", storedValue: "食堂", icon: "fork.knife"),
        DiningOption(title: "自己做饭", storedValue: "居家做饭", icon: "flame.fill")
    ]

    // MARK: - State

    @State private var currentStep: Step = .welcome
    @State private var fieldState = AuraFieldState(smoothFrameTransitions: true)
    @State private var welcomeVisible: Bool = true
    @State private var stepsRevealed: Bool = false
    @State private var hasScrolledOverflowCard: Bool = false
    @State private var isTransitioningToHome: Bool = false

    // Step 1: 气韵底色
    @State private var thermalChoice: ThermalChoice = .neutral
    @State private var clarityChoice: ClarityChoice = .clear
    @State private var vitalityChoice: VitalityChoice = .full

    // Step 2: 避坑边界
    @State private var selectedSafetyFlags: [String] = []
    @State private var selectedDietAvoids: [String] = []
    @State private var diningEnvironment: String = "外卖"

    // Step 3: 自动感知
    @State private var isFetchingWeather: Bool = false
    @State private var weatherGranted: Bool = false
    @State private var weatherStatusText: String = "自动感应冷暖、湿度、露点与气压"

    @State private var city: String = "深圳"
    @State private var weatherTempC: Double = 23.0
    @State private var weatherApparentTempC: Double = 23.0
    @State private var weatherCondition: String = "晴"
    @State private var weatherHumidity: Double = 60.0
    @State private var weatherDewPointC: Double = 15.0
    @State private var weatherPressureHpa: Double = 1014.0
    @State private var weatherTempDelta24hC: Double = 0.0
    @State private var weatherWindKmh: Double = 8.0
    @State private var weatherSource: String = "默认"

    @State private var isFetchingMotion: Bool = false
    @State private var motionGranted: Bool = false
    @State private var motionStatusText: String = "用 iPhone 步数感知久坐与消耗，无需手表"

    private var liveAuraLine: String {
        if clarityChoice == .heavy && thermalChoice == .cool {
            return "微凉伴一点发沉，适合先暖一暖、慢慢蓄能"
        }
        if clarityChoice == .heavy {
            return "云雾略沉，正适合借点轻动或温水把气韵疏开"
        }
        if thermalChoice == .cool {
            return "暮山微凉底色，平时多备口温热的会更舒服"
        }
        if thermalChoice == .warm {
            return "晚霞微暖底色，少一点燥辣冰饮就能稳住清润"
        }
        if vitalityChoice == .recharging {
            return "气力正在温柔蓄能，不急着硬撑"
        }
        return "气韵清透饱满，按你顺手的节奏生活就好"
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            AuraFieldPalette.daylightBackground.ignoresSafeArea()

            AuraDiffusedMistView(
                thermal: thermalChoice.previewThermal,
                clarity: clarityChoice.previewClarity,
                vitality: vitalityChoice.previewVitality,
                state: fieldState
            )
            .ignoresSafeArea()

            if currentStep == .welcome {
                welcomeOverlay
            } else {
                GeometryReader { screenGeo in
                    let maxCardHeight = max(360, screenGeo.size.height * 0.56)
                    let showStepsChrome = stepsRevealed && !isTransitioningToHome

                    VStack(spacing: 0) {
                        topProgressBar
                            .padding(.horizontal, 20)
                            .padding(.top, 12)
                            .opacity(showStepsChrome ? 1 : 0)
                            .offset(y: showStepsChrome ? 0 : -8)

                        auraPreviewStage(showCaption: showStepsChrome)

                        VStack(spacing: 0) {
                            ViewThatFits(in: .vertical) {
                                stepCardView
                                ZStack(alignment: .bottom) {
                                    ScrollView(.vertical, showsIndicators: true) {
                                        stepCardView
                                    }
                                    .scrollIndicators(.visible)
                                    .simultaneousGesture(
                                        DragGesture().onChanged { value in
                                            if value.translation.height < -8, !hasScrolledOverflowCard {
                                                withAnimation(.easeOut(duration: 0.25)) {
                                                    hasScrolledOverflowCard = true
                                                }
                                            }
                                        }
                                    )

                                    if !hasScrolledOverflowCard {
                                        ZStack(alignment: .bottom) {
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(0),
                                                    Color.white.opacity(0.68)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                            .frame(height: 44)

                                            HStack(spacing: 4) {
                                                Image(systemName: "chevron.compact.down")
                                                    .font(.system(size: 12, weight: .semibold))
                                                Text("上滑查看更多")
                                                    .font(.system(size: 11, weight: .medium))
                                            }
                                            .foregroundStyle(AuraTheme.secondaryText)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(Color.white.opacity(0.76), in: Capsule())
                                            .padding(.bottom, 8)
                                        }
                                        .allowsHitTesting(false)
                                        .transition(.opacity)
                                    }
                                }
                                .frame(maxHeight: maxCardHeight)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)

                            bottomActionBar
                        }
                        .opacity(showStepsChrome ? 1 : 0)
                        .offset(y: showStepsChrome ? 0 : 26)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onChange(of: currentStep) { _, _ in
            hasScrolledOverflowCard = false
        }
        .environment(\.colorScheme, .light)
    }

    private var stepCardView: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(currentStep.heading)
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
                Text(currentStep.caption)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }

            switch currentStep {
            case .welcome:
                EmptyView()
            case .auraBaseline:
                stepAuraBaseline
            case .boundaries:
                stepBoundaries
            case .sensing:
                stepSensing
            }
        }
        .padding(18)
        .auraFrostedCard(cornerRadius: 24)
        .animation(.easeInOut(duration: 0.26), value: currentStep)
    }

    // MARK: - Welcome Opening

    private var welcomeOverlay: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 270)
                .contentShape(Rectangle())
                .background(
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .global)
                        Color.clear
                            .onAppear {
                                fieldState.updateAuraAnchor(
                                    center: CGPoint(x: frame.midX, y: frame.midY),
                                    radius: 96
                                )
                            }
                            .onChange(of: frame) { _, newFrame in
                                fieldState.updateAuraAnchor(
                                    center: CGPoint(x: newFrame.midX, y: newFrame.midY),
                                    radius: 96
                                )
                            }
                    }
                )
                .onTapGesture {
                    HapticFeedback.impact(.light)
                    fieldState.registerTap()
                }

            Spacer(minLength: 16)

            VStack(spacing: 12) {
                Text("AURALIFE")
                    .font(.system(size: 11, weight: .medium))
                    .tracking(3.2)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.85))

                Text("照见此刻的身体平衡")
                    .font(.system(size: 26, weight: .semibold, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)

                Text("不打卡，不焦虑，随天时与日常轻声调和")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .opacity(welcomeVisible ? 1 : 0)
            .offset(y: welcomeVisible ? 0 : -14)

            Spacer(minLength: 28)

            Button {
                enterOnboardingFromWelcome()
            } label: {
                Text("开始感受")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(AuraTheme.primaryText.opacity(0.88), in: Capsule())
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 34)
            .opacity(welcomeVisible ? 1 : 0)
            .offset(y: welcomeVisible ? 0 : -14)
        }
    }

    private func enterOnboardingFromWelcome() {
        guard welcomeVisible else { return }
        HapticFeedback.impact(.light)
        fieldState.registerTap()
        withAnimation(.easeOut(duration: 0.28)) {
            welcomeVisible = false
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            stepsRevealed = false
            currentStep = .auraBaseline
            try? await Task.sleep(for: .milliseconds(40))
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.62)) {
                stepsRevealed = true
            }
        }
    }

    // MARK: - Top Bar & Live Aura Stage

    private var topProgressBar: some View {
        let currentIndex = currentStep.progressIndex ?? 0
        return HStack(spacing: 12) {
            if currentStep != .auraBaseline {
                Button {
                    HapticFeedback.impact(.light)
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                        currentStep = Step(rawValue: currentStep.rawValue - 1) ?? .auraBaseline
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AuraTheme.primaryText)
                        .frame(width: 32, height: 32)
                        .background {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .overlay(Circle().fill(Color.white.opacity(0.45)))
                                .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("返回上一步")
            } else {
                Spacer().frame(width: 32, height: 32)
            }

            HStack(spacing: 6) {
                ForEach(Step.progressSteps, id: \.rawValue) { step in
                    let idx = step.progressIndex ?? 0
                    Capsule()
                        .fill(idx <= currentIndex ? AuraTheme.primaryText.opacity(0.68) : AuraTheme.primaryText.opacity(0.14))
                        .frame(height: 3)
                        .animation(.easeInOut(duration: 0.25), value: currentStep)
                }
            }

            Text("\(currentIndex + 1)/\(Step.progressSteps.count)")
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(AuraTheme.secondaryText)
                .frame(width: 32, alignment: .trailing)
        }
    }

    private func auraPreviewStage(showCaption: Bool) -> some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: 175)
                .contentShape(Rectangle())
                .background(
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .global)
                        Color.clear
                            .onAppear { syncPreviewStageAnchor(frame) }
                            .onChange(of: frame) { _, newFrame in syncPreviewStageAnchor(newFrame) }
                            .onChange(of: isTransitioningToHome) { _, _ in syncPreviewStageAnchor(frame) }
                    }
                )
                .onTapGesture {
                    HapticFeedback.impact(.light)
                    fieldState.registerTap()
                }

            Text(liveAuraLine)
                .font(.system(size: 15, weight: .medium, design: .serif))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.84))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.bottom, 14)
                .opacity(showCaption ? 1 : 0)
                .offset(y: showCaption ? 0 : 8)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.35), value: liveAuraLine)
        }
    }

    private func syncPreviewStageAnchor(_ frame: CGRect) {
        guard frame.width > 0, frame.height > 0 else { return }
        if isTransitioningToHome {
            fieldState.updateAuraAnchor(
                center: CGPoint(x: frame.midX, y: frame.minY + 185),
                radius: 96
            )
        } else {
            let radius = min(96, max(78, frame.height * 0.36))
            fieldState.updateAuraAnchor(
                center: CGPoint(x: frame.midX, y: frame.midY),
                radius: radius
            )
        }
    }

    // MARK: - Step 1: 唤醒气韵底色

    private var stepAuraBaseline: some View {
        VStack(alignment: .leading, spacing: 20) {
            singleChoiceGroup(
                question: "平时怕冷还是怕热？",
                options: ThermalChoice.allCases,
                selection: $thermalChoice
            )

            singleChoiceGroup(
                question: "身体常觉得轻快还是发沉？",
                options: ClarityChoice.allCases,
                selection: $clarityChoice
            )

            singleChoiceGroup(
                question: "这阵子精力底气怎么样？",
                options: VitalityChoice.allCases,
                selection: $vitalityChoice
            )
        }
    }

    private func singleChoiceGroup<Option: Identifiable & RawRepresentable>(
        question: String,
        options: [Option],
        selection: Binding<Option>
    ) -> some View where Option.RawValue == String, Option: Equatable {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(question)

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(options) { option in
                    let isSelected = selection.wrappedValue == option
                    onboardingChip(title: option.rawValue, isSelected: isSelected) {
                        HapticFeedback.impact(.light)
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selection.wrappedValue = option
                        }
                        fieldState.registerTap()
                    }
                }
            }
        }
    }

    // MARK: - Step 2: 避坑边界

    private var stepBoundaries: some View {
        VStack(alignment: .leading, spacing: 16) {
            multiChipGroup(
                title: "当下特别留意",
                optionalNote: "选填",
                presets: UserConstitutionProfile.safetyFlagPresets,
                selected: $selectedSafetyFlags
            )

            multiChipGroup(
                title: "绝对不吃（忌口）",
                optionalNote: "选填",
                presets: Self.dietAvoidPresets,
                selected: $selectedDietAvoids
            )

            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("平时吃饭多靠哪样？")

                HStack(spacing: 8) {
                    ForEach(Self.diningOptions) { option in
                        let isSelected = diningEnvironment == option.storedValue
                        onboardingChip(
                            title: option.title,
                            icon: option.icon,
                            isSelected: isSelected,
                            fillWidth: true
                        ) {
                            HapticFeedback.impact(.light)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                diningEnvironment = option.storedValue
                            }
                        }
                    }
                }
            }
        }
    }

    private func multiChipGroup(
        title: String,
        optionalNote: String? = nil,
        presets: [String],
        selected: Binding<[String]>
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(title, optionalNote: optionalNote)

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(presets, id: \.self) { item in
                    let isSelected = selected.wrappedValue.contains(item)
                    onboardingChip(title: item, isSelected: isSelected) {
                        HapticFeedback.impact(.light)
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if isSelected {
                                selected.wrappedValue.removeAll { $0 == item }
                            } else {
                                selected.wrappedValue.append(item)
                            }
                        }
                    }
                }
            }
        }
    }

    private func sectionTitle(_ title: String, optionalNote: String? = nil) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AuraTheme.primaryText.opacity(0.90))
            if let optionalNote {
                Text(optionalNote)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
            }
        }
    }

    private func onboardingChip(
        title: String,
        icon: String? = nil,
        isSelected: Bool,
        fillWidth: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .medium))
                }
                Text(title)
                    .font(.system(size: 14, weight: isSelected ? .medium : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? .white : AuraTheme.primaryText.opacity(0.88))
            .padding(.horizontal, fillWidth ? 10 : 14)
            .padding(.vertical, 9)
            .frame(maxWidth: fillWidth ? .infinity : nil)
            .background(
                isSelected ? AuraTheme.primaryText.opacity(0.86) : Color.white.opacity(0.64),
                in: Capsule()
            )
            .shadow(color: Color.black.opacity(isSelected ? 0 : 0.03), radius: 5, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Step 3: 自动感知授权

    private var stepSensing: some View {
        VStack(alignment: .leading, spacing: 12) {
            sensingRow(
                icon: "cloud.sun.fill",
                title: "天气定位感知",
                detail: weatherStatusText,
                isDone: weatherGranted,
                isLoading: isFetchingWeather,
                buttonTitle: weatherGranted ? "已开启" : "开启天气"
            ) {
                Task { await requestWeatherInOnboarding() }
            }

            sensingRow(
                icon: "figure.walk",
                title: "本机活动感知",
                detail: motionStatusText,
                isDone: motionGranted,
                isLoading: isFetchingMotion,
                buttonTitle: motionGranted ? "已开启" : "开启步数"
            ) {
                Task { await requestMotionInOnboarding() }
            }
        }
    }

    private func sensingRow(
        icon: String,
        title: String,
        detail: String,
        isDone: Bool,
        isLoading: Bool,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isDone ? AuraTheme.sageGreen : AuraTheme.primaryText.opacity(0.78))
                .frame(width: 36, height: 36)
                .background(
                    isDone ? AuraTheme.sageGreen.opacity(0.14) : AuraTheme.primaryText.opacity(0.06),
                    in: Circle()
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.90))
                Text(detail)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Button(action: action) {
                Group {
                    if isLoading {
                        ProgressView().controlSize(.mini)
                    } else if isDone {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .semibold))
                            Text(buttonTitle)
                                .font(.system(size: 13, weight: .medium))
                        }
                    } else {
                        Text(buttonTitle)
                            .font(.system(size: 13, weight: .medium))
                    }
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
            .disabled(isLoading || isDone)
        }
        .padding(14)
        .background(
            Color.white.opacity(0.56),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    // MARK: - Bottom Bar

    private var bottomActionBar: some View {
        Button {
            advanceOrComplete()
        } label: {
            Text(currentStep == .sensing ? "看看此刻的气韵" : "继续")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(AuraTheme.primaryText.opacity(0.88), in: Capsule())
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    // MARK: - Actions & Persistence

    private func advanceOrComplete() {
        switch currentStep {
        case .welcome:
            enterOnboardingFromWelcome()
        case .auraBaseline:
            HapticFeedback.impact(.light)
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                currentStep = .boundaries
            }
        case .boundaries:
            HapticFeedback.impact(.light)
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                currentStep = .sensing
            }
        case .sensing:
            persistAndComplete()
        }
    }

    private func requestWeatherInOnboarding() async {
        isFetchingWeather = true
        defer { isFetchingWeather = false }

        if let weather = await WeatherContextService.shared.fetchCurrentWeather() {
            city = weather.city
            weatherTempC = weather.tempC
            weatherApparentTempC = weather.apparentTempC
            weatherCondition = weather.condition
            weatherHumidity = weather.humidityPercent
            weatherDewPointC = weather.dewPointC
            weatherPressureHpa = weather.pressureHpa
            weatherTempDelta24hC = weather.tempDelta24hC
            weatherWindKmh = weather.windSpeedKmh
            weatherSource = weather.source
            weatherGranted = true
            weatherStatusText = "已感知：\(weather.city) \(Int(weather.tempC.rounded()))°C \(weather.condition)"
        } else {
            weatherStatusText = "暂未拿到定位，已先按 \(city) 天气作为参考"
        }
    }

    private func requestMotionInOnboarding() async {
        isFetchingMotion = true
        defer { isFetchingMotion = false }

        let motion = await MotionActivityContextService.shared.refreshActivitySnapshot()
        if motion.isAvailable {
            motionGranted = true
            motionStatusText = "已开启 · 今日已走 \(motion.todaySteps) 步"
        } else {
            motionStatusText = "当前设备暂不支持步数感知，已为你自动跳过"
        }
    }

    private func mappedConstitutionTags() -> [String] {
        var tags: [String] = []
        switch thermalChoice {
        case .cool: tags.append("阳虚偏寒")
        case .warm: tags.append("内热偏燥")
        case .neutral: break
        }
        if clarityChoice == .heavy {
            tags.append("痰湿倾向")
        }
        if vitalityChoice == .recharging {
            tags.append("气虚倾向")
        }
        return tags.isEmpty ? ["平和质"] : tags
    }

    private func clearExistingUserDataForRebuild() {
        let profiles = (try? modelContext.fetch(FetchDescriptor<UserConstitutionProfile>())) ?? []
        profiles.forEach { modelContext.delete($0) }

        let phases = (try? modelContext.fetch(FetchDescriptor<RegimenPhase>())) ?? []
        phases.forEach { modelContext.delete($0) }

        let snapshots = (try? modelContext.fetch(FetchDescriptor<DailyContextSnapshot>())) ?? []
        snapshots.forEach { modelContext.delete($0) }

        let records = (try? modelContext.fetch(FetchDescriptor<ConstitutionEvolutionRecord>())) ?? []
        records.forEach { modelContext.delete($0) }
    }

    private func persistAndComplete() {
        guard !isTransitioningToHome else { return }
        clearExistingUserDataForRebuild()

        let tags = mappedConstitutionTags()
        let profile = UserConstitutionProfile(
            gender: "未设置",
            ageRange: "未设置",
            healthSafetyFlags: selectedSafetyFlags,
            heightCM: 170.0,
            weightKG: 65.0,
            targetWeightKG: 65.0,
            constitutionTags: tags,
            customSymptoms: [],
            dietaryPreferences: selectedDietAvoids,
            fitnessPreferences: [],
            toleranceNotes: [],
            constitutionConfidencePercent: 75,
            assessmentMethod: "极简气韵冷启动",
            needsCalibrationTrial: false,
            diningEnvironment: diningEnvironment,
            rawReportSummary: ""
        )
        modelContext.insert(profile)

        let phase = RegimenPhase(
            stageKind: .maintenance,
            phaseName: "日常动态平衡期",
            therapeuticPrinciple: "顺应时令与日常体感，动态稳住饮食起居节奏",
            exitCriteria: "整体状态稳妥轻快，饮食作息从容舒适",
            nextStageHint: "随天时气候、活动负荷与偶尔放纵后的找回持续动态微调",
            startDate: .now,
            plannedDays: 14,
            status: .active,
            triggerSummary: "极简气韵冷启动",
            greenLightFoods: ["温热蛋白", "时令热蔬", "常温或温热饮品"],
            yellowLightFoods: ["精制甜食适量", "常温水果少量"],
            redLightFoods: selectedDietAvoids.isEmpty ? ["空腹过量生冷冰饮"] : selectedDietAvoids + ["空腹过量生冷冰饮"]
        )
        modelContext.insert(phase)

        let evolutionRecord = ConstitutionEvolutionRecord(
            date: .now,
            phaseName: phase.phaseName,
            stageKind: phase.stageKind,
            therapeuticPrinciple: phase.therapeuticPrinciple,
            outcomeTitle: "首次开启气韵",
            clinicalNote: "初设底色：\(tags.joined(separator: "、"))；就餐场景：\(diningEnvironment)。",
            constitutionSnapshotTags: tags,
            deltaSummary: "完成极简冷启动",
            toleranceNote: ""
        )
        modelContext.insert(evolutionRecord)

        let solar = SolarTermCalculator.term(for: .now)
        let snapshot = DailyContextSnapshot(
            date: .now,
            weatherTempC: weatherTempC,
            weatherApparentTempC: weatherApparentTempC,
            weatherCondition: weatherCondition,
            city: city,
            weatherHumidity: weatherHumidity,
            weatherDewPointC: weatherDewPointC,
            weatherPressureHpa: weatherPressureHpa,
            weatherTempDelta24hC: weatherTempDelta24hC,
            weatherWindSpeedKmh: weatherWindKmh,
            weatherSource: weatherSource,
            solarTermName: solar.name,
            userReportedSymptoms: [],
            recoveryPhase: phase.badgeText(for: .now),
            therapeuticPrinciple: phase.therapeuticPrinciple,
            regimenPhase: phase
        )
        modelContext.insert(snapshot)

        let profileContext = AIProfileContext(profile: profile)
        let snapshotContext = AISnapshotContext(snapshot: snapshot)
        let plan = AIService.offlineMultiDayPlan(daysCount: 1, profile: profileContext, snapshot: snapshotContext)

        var cards: [ActionCard] = []
        if let firstDay = plan.days.first {
            for (index, item) in firstDay.cards.enumerated() {
                let adapted = DietaryAdaptationHelper.adaptPayload(
                    item,
                    diningEnvironment: diningEnvironment,
                    dietaryPreferences: selectedDietAvoids,
                    healthSafetyFlags: selectedSafetyFlags
                )
                let card = ActionCard(
                    category: adapted.resolvedCategory,
                    timeSlot: adapted.timeSlot,
                    title: adapted.title,
                    actionDetail: adapted.actionDetail,
                    reasoning: adapted.clampedReasoning,
                    corePrinciple: adapted.corePrinciple,
                    flexibleSwapHint: adapted.flexibleSwapHint,
                    isCompleted: false,
                    sortOrder: index,
                    snapshot: snapshot
                )
                modelContext.insert(card)
                cards.append(card)
            }
        }
        snapshot.actionCards = cards

        try? modelContext.save()
        HapticFeedback.notify(.success)
        fieldState.registerTap()
        withAnimation(.easeInOut(duration: 0.38)) {
            isTransitioningToHome = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            onCompleted()
        }
    }
}

#Preview("极简 3 屏建档") {
    OnboardingFlowView(onCompleted: {})
        .modelContainer(PreviewSupport.makeContainer())
}
