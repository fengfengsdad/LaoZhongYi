import SwiftUI

/// 冷启动首屏动画（晴和 / Fair）：
/// 与原生 LaunchScreen（`LaunchBackground` 暖米白）零闪白无缝衔接，
/// 复用「方案一 · 漫散晴空柔雾」图标色系：柔雾初醒 → 停顿一息 → 雾散入晴，交棒给实时流动的气韵场。
struct FairLaunchSplashView: View {
    let showWordmark: Bool
    let onBeginReveal: () -> Void
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var skyOpacity: Double = 0
    @State private var orbOpacity: Double = 0
    @State private var orbScale: CGFloat = 0.74
    @State private var wordmarkOpacity: Double = 0
    @State private var wordmarkOffsetY: CGFloat = 10
    @State private var curtainOpacity: Double = 1
    @State private var hasStarted: Bool = false

    private var prefersChineseBrand: Bool {
        Locale.preferredLanguages.first?.hasPrefix("zh") ?? true
    }

    var body: some View {
        GeometryReader { proxy in
            let orbDiameter = min(proxy.size.width * 0.76, 320)

            ZStack {
                // 底层与原生 LaunchBackground (#F8F4EA) 完全一致，首帧零闪白
                AuraFieldPalette.daylightBackground
                    .ignoresSafeArea()

                // 晴空天青柔雾背景（呼应方案一 App Icon 天色）
                LinearGradient(
                    colors: [
                        Color(red: 0.655, green: 0.804, blue: 0.914).opacity(0.68),
                        Color(red: 0.910, green: 0.941, blue: 0.949).opacity(0.45),
                        AuraFieldPalette.daylightBackground
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .opacity(skyOpacity)

                VStack(spacing: 0) {
                    Spacer(minLength: proxy.size.height * 0.14)

                    // 与方案一 App Icon 同源的漫散晴空柔雾光晕
                    ZStack {
                        // 外层浅青玉漫散光晕
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 0.690, green: 0.840, blue: 0.772).opacity(0.42),
                                        Color(red: 0.690, green: 0.840, blue: 0.772).opacity(0.0)
                                    ],
                                    center: UnitPoint(x: 0.56, y: 0.46),
                                    startRadius: orbDiameter * 0.08,
                                    endRadius: orbDiameter * 0.58
                                )
                            )
                            .frame(width: orbDiameter * 1.18, height: orbDiameter * 1.18)
                            .blur(radius: 26)

                        // 中层暖杏日光柔雾核
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 0.960, green: 0.760, blue: 0.502).opacity(0.84),
                                        Color(red: 0.955, green: 0.800, blue: 0.580).opacity(0.38),
                                        Color(red: 0.955, green: 0.800, blue: 0.580).opacity(0.0)
                                    ],
                                    center: .center,
                                    startRadius: orbDiameter * 0.04,
                                    endRadius: orbDiameter * 0.46
                                )
                            )
                            .frame(width: orbDiameter * 0.92, height: orbDiameter * 0.92)
                            .blur(radius: 22)

                        // 中心暖白微光（微偏左上，营造自然呼吸立体感）
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 1.0, green: 0.965, blue: 0.885).opacity(0.86),
                                        Color(red: 1.0, green: 0.965, blue: 0.885).opacity(0.0)
                                    ],
                                    center: UnitPoint(x: 0.45, y: 0.44),
                                    startRadius: 4,
                                    endRadius: orbDiameter * 0.28
                                )
                            )
                            .frame(width: orbDiameter * 0.56, height: orbDiameter * 0.56)
                            .blur(radius: 14)
                    }
                    .scaleEffect(orbScale)
                    .opacity(orbOpacity)

                    if showWordmark {
                        brandWordmark
                            .padding(.top, 18)
                            .opacity(wordmarkOpacity)
                            .offset(y: wordmarkOffsetY)
                    }

                    Spacer(minLength: proxy.size.height * 0.24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .opacity(curtainOpacity)
            .allowsHitTesting(curtainOpacity > 0.15)
        }
        .environment(\.colorScheme, .light)
        .task {
            guard !hasStarted else { return }
            hasStarted = true
            await runLaunchChoreography()
        }
    }

    // MARK: - Brand Wordmark

    @ViewBuilder
    private var brandWordmark: some View {
        VStack(spacing: 7) {
            if prefersChineseBrand {
                Text("晴和")
                    .font(.system(size: 28, weight: .regular, design: .serif))
                    .tracking(6.0)
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))

                Text("FAIR")
                    .font(.system(size: 10.5, weight: .medium))
                    .tracking(4.4)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.68))
            } else {
                Text("Fair")
                    .font(.system(size: 30, weight: .regular, design: .serif))
                    .tracking(2.4)
                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))

                Text("晴和")
                    .font(.system(size: 12, weight: .regular, design: .serif))
                    .tracking(4.0)
                    .foregroundStyle(AuraTheme.secondaryText.opacity(0.68))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("晴和 Fair")
    }

    // MARK: - Choreography

    private func runLaunchChoreography() async {
        if reduceMotion {
            skyOpacity = 1
            orbOpacity = 1
            orbScale = 1
            wordmarkOpacity = showWordmark ? 1 : 0
            wordmarkOffsetY = 0
            try? await Task.sleep(for: .milliseconds(showWordmark ? 450 : 220))
            onBeginReveal()
            withAnimation(.easeOut(duration: 0.30)) {
                curtainOpacity = 0
            }
            try? await Task.sleep(for: .milliseconds(320))
            onFinished()
            return
        }

        // 稍作 30ms 稳帧，确保从系统 LaunchScreen 无缝接管
        try? await Task.sleep(for: .milliseconds(30))

        // 第一拍：晴空柔雾徐徐绽开 + 品牌落款浮现
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.62)) {
            skyOpacity = 1
            orbOpacity = 1
            orbScale = 1.0
        }

        if showWordmark {
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.52)) {
                wordmarkOpacity = 1
                wordmarkOffsetY = 0
            }

            // 第二拍：停顿一息，柔雾轻缓吸气微张
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeInOut(duration: 0.40)) {
                orbScale = 1.06
            }
            try? await Task.sleep(for: .milliseconds(320))

            // 第三拍：文字轻退，柔雾散入实时晴空天幕
            withAnimation(.easeOut(duration: 0.24)) {
                wordmarkOpacity = 0
                wordmarkOffsetY = -6
            }
            try? await Task.sleep(for: .milliseconds(110))
        } else {
            // 首次进入建档流时直接以轻柔一息过渡，不重复展示品牌字标
            try? await Task.sleep(for: .milliseconds(420))
        }

        onBeginReveal()
        withAnimation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.48)) {
            orbScale = 1.24
            curtainOpacity = 0
        }
        try? await Task.sleep(for: .milliseconds(500))
        onFinished()
    }
}

#Preview("回访启动") {
    FairLaunchSplashView(showWordmark: true, onBeginReveal: {}, onFinished: {})
}
