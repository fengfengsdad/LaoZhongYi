import Combine
import SwiftUI

/// 首页气韵场的共享状态：由滚动内容写入球的位置，由背景气韵场读取。
/// 首页主体不读取这些属性，滚动时只有气韵场会重绘。
@MainActor
@Observable
final class AuraFieldState {
    var orbCenter: CGPoint = CGPoint(x: 200, y: 260)
    var orbRadius: CGFloat = 96
    /// 0 = 球在初始位置；1 = 球已滑出，气韵退到两侧
    var settle: CGFloat = 0
    var tapDate: Date = .distantPast
    var smoothFrameTransitions: Bool = false
    private(set) var hasAnchoredFrame: Bool = false

    @ObservationIgnored private var restCenterY: CGFloat?

    init(smoothFrameTransitions: Bool = false) {
        self.smoothFrameTransitions = smoothFrameTransitions
    }

    func updateOrbFrame(_ frame: CGRect) {
        guard frame.width > 0, frame.height > 0 else { return }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let radius = min(frame.width, frame.height) * 0.32
        orbCenter = center
        orbRadius = radius
        hasAnchoredFrame = true
        if smoothFrameTransitions {
            settle = 0
        } else {
            if restCenterY == nil { restCenterY = center.y }
            let rest = restCenterY ?? center.y
            settle = min(1, max(0, (rest - center.y) / max(rest + radius, 1)))
        }
    }

    func updateAuraAnchor(center: CGPoint, radius: CGFloat) {
        guard radius > 0 else { return }
        orbCenter = center
        orbRadius = radius
        settle = 0
        hasAnchoredFrame = true
    }

    func registerTap() {
        tapDate = .now
    }
}

/// 平和态配色方案（默认锁定 `moonPearl` 月白珍珠，其余方案保留供 Debug 预览调试）。
enum AuraNeutralPalettePreset: Int, CaseIterable, Identifiable, Sendable {
    case moonPearl = 0
    case softJade = 1
    case morningChampagne = 2
    case songCeladon = 3
    case twilightLavender = 4

    var id: Int { rawValue }

    var shortName: String {
        switch self {
        case .moonPearl: return "月白珍珠"
        case .softJade: return "淡青玉"
        case .morningChampagne: return "晨曦香槟"
        case .songCeladon: return "汝窑天青"
        case .twilightLavender: return "暮山烟紫"
        }
    }

    var subtitle: String {
        switch self {
        case .moonPearl: return "正式默认 · 不寒不热，极简月光柔雾"
        case .softJade: return "温润淡青玉"
        case .morningChampagne: return "清晨薄光 · 浅香槟"
        case .songCeladon: return "雨后青瓷 · 去绿留青"
        case .twilightLavender: return "山间暮岚 · 空灵冥想"
        }
    }

    var swatchColor: Color {
        switch self {
        case .moonPearl: return Color(red: 0.910, green: 0.890, blue: 0.840)
        case .softJade: return Color(red: 0.425, green: 0.620, blue: 0.575)
        case .morningChampagne: return Color(red: 0.865, green: 0.815, blue: 0.705)
        case .songCeladon: return Color(red: 0.585, green: 0.710, blue: 0.700)
        case .twilightLavender: return Color(red: 0.715, green: 0.675, blue: 0.775)
        }
    }
}

enum AuraFieldPalette {
    /// 与 AuraField.metal 中平和晴空底色一致的晨光暖米白。
    static let daylightBackground = Color(red: 0.972, green: 0.955, blue: 0.918)

    /// 与 AuraField.metal 中深色天幕基色一致的深暗岩底色（供 Debug 对比模式使用）。
    static let inkBackground = Color(red: 0.095, green: 0.092, blue: 0.088)

    /// 与晴空无边界柔光雾（auraDiffusedMist）一致的界面点缀色：暮山蓝紫 ↔ 晨光暖玉 ↔ 晚霞蜜杏。
    static func daylightAccentColor(thermal: Double) -> Color {
        let cold = (0.470, 0.455, 0.780)
        let neutral = (0.855, 0.655, 0.370)
        let warm = (0.880, 0.495, 0.255)
        let t = min(1, max(-1, thermal))
        let b = t < 0 ? cold : warm
        let k = abs(t)
        return Color(
            red: neutral.0 + (b.0 - neutral.0) * k,
            green: neutral.1 + (b.1 - neutral.1) * k,
            blue: neutral.2 + (b.2 - neutral.2) * k
        )
    }

    /// 与 AuraField.metal 中 smokeColor 一致的色相锚点（默认：霜蓝 ↔ 月白珍珠 ↔ 琥珀金）。
    static func smokeColor(thermal: Double, preset: AuraNeutralPalettePreset = .moonPearl) -> Color {
        let cold = (0.520, 0.720, 0.900)
        let mid: (Double, Double, Double)
        switch preset {
        case .moonPearl: mid = (0.910, 0.890, 0.840)
        case .softJade: mid = (0.425, 0.620, 0.575)
        case .morningChampagne: mid = (0.865, 0.815, 0.705)
        case .songCeladon: mid = (0.585, 0.710, 0.700)
        case .twilightLavender: mid = (0.715, 0.675, 0.775)
        }
        let amber = preset == .morningChampagne ? (0.910, 0.580, 0.265) : (0.875, 0.651, 0.353)
        let t = min(1, max(-1, thermal))
        let b = t < 0 ? cold : amber
        let k = abs(t)
        return Color(
            red: mid.0 + (b.0 - mid.0) * k,
            green: mid.1 + (b.1 - mid.1) * k,
            blue: mid.2 + (b.2 - mid.2) * k
        )
    }
}

/// 连续相位积分时钟：避免在 Shader 中直接把动态速度/频率乘以绝对时间，导致清沉/蓄能切换时动画瞬间加速。
@MainActor
private final class AuraPhaseClock {
    struct Sample {
        let elapsed: Float
        let driftY: Float
        let breathPhase: Float
        let center: CGPoint
        let radius: CGFloat
    }

    private var lastDate: Date?
    private var elapsedTime: Double = 0
    private var driftY: Double = 0
    private var breathPhase: Double = 0
    private var smoothedCenter: CGPoint?
    private var smoothedRadius: CGFloat?

    func advance(
        to now: Date,
        clarity: Double,
        vitality: Double,
        flowSpeedRange: ClosedRange<Double>,
        periodBase: Double,
        periodSpan: Double,
        targetCenter: CGPoint,
        targetRadius: CGFloat,
        hasAnchoredFrame: Bool,
        smoothFrameTransitions: Bool,
        isPaused: Bool
    ) -> Sample {
        let resolvedCenter: CGPoint
        let resolvedRadius: CGFloat

        if isPaused {
            lastDate = nil
            resolvedCenter = (smoothFrameTransitions ? smoothedCenter : nil) ?? targetCenter
            resolvedRadius = (smoothFrameTransitions ? smoothedRadius : nil) ?? targetRadius
            return Sample(
                elapsed: Float(elapsedTime),
                driftY: Float(driftY),
                breathPhase: Float(breathPhase),
                center: resolvedCenter,
                radius: resolvedRadius
            )
        }

        let dt: Double
        if let lastDate {
            dt = min(0.05, max(0, now.timeIntervalSince(lastDate)))
        } else {
            dt = 0
        }
        self.lastDate = now

        let clampedClarity = min(1, max(0, clarity))
        let clampedVitality = min(1, max(0, vitality))
        let flowSpeed = flowSpeedRange.lowerBound + (flowSpeedRange.upperBound - flowSpeedRange.lowerBound) * clampedClarity
        let riseDir = -0.85 + 1.85 * clampedClarity
        let period = max(1.0, periodBase - clampedVitality * periodSpan)

        elapsedTime += dt
        driftY += dt * riseDir * flowSpeed
        breathPhase = (breathPhase + dt * (2.0 * .pi / period)).truncatingRemainder(dividingBy: 2.0 * .pi)

        if hasAnchoredFrame {
            if smoothFrameTransitions, let prevCenter = smoothedCenter, let prevRadius = smoothedRadius, dt > 0 {
                let alpha = CGFloat(1.0 - exp(-dt * 6.5))
                resolvedCenter = CGPoint(
                    x: prevCenter.x + (targetCenter.x - prevCenter.x) * alpha,
                    y: prevCenter.y + (targetCenter.y - prevCenter.y) * alpha
                )
                resolvedRadius = prevRadius + (targetRadius - prevRadius) * alpha
            } else {
                resolvedCenter = targetCenter
                resolvedRadius = targetRadius
            }
            smoothedCenter = resolvedCenter
            smoothedRadius = resolvedRadius
        } else {
            resolvedCenter = targetCenter
            resolvedRadius = targetRadius
        }

        return Sample(
            elapsed: Float(elapsedTime),
            driftY: Float(driftY),
            breathPhase: Float(breathPhase),
            center: resolvedCenter,
            radius: resolvedRadius
        )
    }
}

/// 全屏气韵场：通透黑玻璃球 + 持续流动的气韵烟（Metal shader）。
struct AuraFieldView: View {
    let thermal: Double
    let clarity: Double
    let vitality: Double
    let state: AuraFieldState
    var neutralPreset: AuraNeutralPalettePreset = .moonPearl
    var isLightBackdrop: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var isVisible = true
    @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var fromValues: SIMD3<Double>
    @State private var toValues: SIMD3<Double>
    @State private var changedAt = Date.distantPast
    @State private var hasSeeded = true
    @State private var phaseClock = AuraPhaseClock()

    private static let transitionDuration: TimeInterval = 1.2

    init(
        thermal: Double,
        clarity: Double,
        vitality: Double,
        state: AuraFieldState,
        neutralPreset: AuraNeutralPalettePreset = .moonPearl,
        isLightBackdrop: Bool = false
    ) {
        self.thermal = thermal
        self.clarity = clarity
        self.vitality = vitality
        self.state = state
        self.neutralPreset = neutralPreset
        self.isLightBackdrop = isLightBackdrop
        let initial = SIMD3(thermal, clarity, vitality)
        _fromValues = State(initialValue: initial)
        _toValues = State(initialValue: initial)
    }

    private var target: SIMD3<Double> {
        SIMD3(thermal, clarity, vitality)
    }

    private var isPaused: Bool {
        reduceMotion || scenePhase != .active || !isVisible
    }

    private var frameInterval: TimeInterval {
        isLowPower ? 1.0 / 30.0 : 1.0 / 60.0
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: frameInterval, paused: isPaused)) { context in
                let now = context.date
                let values = interpolatedValues(at: now)
                let origin = geo.frame(in: .global).origin
                let center = CGPoint(
                    x: state.orbCenter.x - origin.x,
                    y: state.orbCenter.y - origin.y
                )
                let phase = phaseClock.advance(
                    to: now,
                    clarity: values.y,
                    vitality: values.z,
                    flowSpeedRange: 0.14...0.34,
                    periodBase: 7.4,
                    periodSpan: 3.0,
                    targetCenter: center,
                    targetRadius: state.orbRadius,
                    hasAnchoredFrame: state.hasAnchoredFrame,
                    smoothFrameTransitions: state.smoothFrameTransitions,
                    isPaused: isPaused
                )
                let tapAge = Float(min(10, max(0, now.timeIntervalSince(state.tapDate))))

                Rectangle()
                    .fill(Color.black)
                    .colorEffect(
                        ShaderLibrary.auraField(
                            .float2(geo.size),
                            .float(phase.elapsed),
                            .float(phase.driftY),
                            .float(phase.breathPhase),
                            .float(Float(values.x)),
                            .float(Float(values.y)),
                            .float(Float(values.z)),
                            .float2(phase.center),
                            .float(Float(phase.radius)),
                            .float(Float(state.settle)),
                            .float(tapAge),
                            .float(Float(neutralPreset.rawValue)),
                            .float(isLightBackdrop ? 1.0 : 0.0)
                        )
                    )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            isVisible = true
            if !hasSeeded {
                fromValues = target
                toValues = target
                hasSeeded = true
            }
        }
        .onDisappear {
            isVisible = false
        }
        .onChange(of: target) { _, newValue in
            if reduceMotion {
                fromValues = newValue
                toValues = newValue
            } else {
                fromValues = interpolatedValues(at: .now)
                toValues = newValue
                changedAt = .now
            }
        }
        .onReceive(
            NotificationCenter.default
                .publisher(for: Notification.Name.NSProcessInfoPowerStateDidChange)
                .receive(on: DispatchQueue.main)
        ) { _ in
            isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func interpolatedValues(at date: Date) -> SIMD3<Double> {
        let raw = min(1, max(0, date.timeIntervalSince(changedAt) / Self.transitionDuration))
        let eased = raw * raw * (3 - 2 * raw)
        return fromValues + (toValues - fromValues) * eased
    }
}

/// 方案 C 光核色调选项（用于晴空昼光无边界漫散射气韵）。
enum AuraDiffusedCoreStyle: Int, CaseIterable, Identifiable, Sendable {
    case morningAmber = 0
    case moonlitPearl = 1
    case skyCeladon = 2

    var id: Int { rawValue }

    var shortName: String {
        switch self {
        case .morningAmber: return "晨光暖玉"
        case .moonlitPearl: return "月白晴岚"
        case .skyCeladon: return "晴空微青"
        }
    }

    var subtitle: String {
        switch self {
        case .morningAmber: return "概念图 C · 晴空薄云藏暖阳，最温暖积极"
        case .moonlitPearl: return "极简中立 · 晴空月白漫散柔光"
        case .skyCeladon: return "东方清雅 · 晴空淡青玉柔光"
        }
    }

    var swatchColor: Color {
        switch self {
        case .morningAmber: return Color(red: 0.992, green: 0.835, blue: 0.610)
        case .moonlitPearl: return Color(red: 0.945, green: 0.935, blue: 0.900)
        case .skyCeladon: return Color(red: 0.720, green: 0.880, blue: 0.855)
        }
    }
}

/// 方案 C 全屏气韵场：晴空昼光背景 + 无棱角柔光气核 + 宽幅漫散柔雾（Metal shader）。
struct AuraDiffusedMistView: View {
    let thermal: Double
    let clarity: Double
    let vitality: Double
    let state: AuraFieldState
    var coreStyle: AuraDiffusedCoreStyle = .morningAmber

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var isVisible = true
    @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var fromValues: SIMD3<Double>
    @State private var toValues: SIMD3<Double>
    @State private var changedAt = Date.distantPast
    @State private var hasSeeded = true
    @State private var phaseClock = AuraPhaseClock()

    private static let transitionDuration: TimeInterval = 1.2

    init(
        thermal: Double,
        clarity: Double,
        vitality: Double,
        state: AuraFieldState,
        coreStyle: AuraDiffusedCoreStyle = .morningAmber
    ) {
        self.thermal = thermal
        self.clarity = clarity
        self.vitality = vitality
        self.state = state
        self.coreStyle = coreStyle
        let initial = SIMD3(thermal, clarity, vitality)
        _fromValues = State(initialValue: initial)
        _toValues = State(initialValue: initial)
    }

    private var target: SIMD3<Double> {
        SIMD3(thermal, clarity, vitality)
    }

    private var isPaused: Bool {
        reduceMotion || scenePhase != .active || !isVisible
    }

    private var frameInterval: TimeInterval {
        isLowPower ? 1.0 / 30.0 : 1.0 / 60.0
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: frameInterval, paused: isPaused)) { context in
                let now = context.date
                let values = interpolatedValues(at: now)
                let origin = geo.frame(in: .global).origin
                let center = CGPoint(
                    x: state.orbCenter.x - origin.x,
                    y: state.orbCenter.y - origin.y
                )
                let phase = phaseClock.advance(
                    to: now,
                    clarity: values.y,
                    vitality: values.z,
                    flowSpeedRange: 0.08...0.28,
                    periodBase: 7.8,
                    periodSpan: 3.2,
                    targetCenter: center,
                    targetRadius: state.orbRadius,
                    hasAnchoredFrame: state.hasAnchoredFrame,
                    smoothFrameTransitions: state.smoothFrameTransitions,
                    isPaused: isPaused
                )
                let tapAge = Float(min(10, max(0, now.timeIntervalSince(state.tapDate))))

                Rectangle()
                    .fill(Color(red: 0.972, green: 0.955, blue: 0.918))
                    .colorEffect(
                        ShaderLibrary.auraDiffusedMist(
                            .float2(geo.size),
                            .float(phase.elapsed),
                            .float(phase.driftY),
                            .float(phase.breathPhase),
                            .float(Float(values.x)),
                            .float(Float(values.y)),
                            .float(Float(values.z)),
                            .float2(phase.center),
                            .float(Float(phase.radius)),
                            .float(Float(state.settle)),
                            .float(tapAge),
                            .float(Float(coreStyle.rawValue))
                        )
                    )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            isVisible = true
            if !hasSeeded {
                fromValues = target
                toValues = target
                hasSeeded = true
            }
        }
        .onDisappear {
            isVisible = false
        }
        .onChange(of: target) { _, newValue in
            if reduceMotion {
                fromValues = newValue
                toValues = newValue
            } else {
                fromValues = interpolatedValues(at: .now)
                toValues = newValue
                changedAt = .now
            }
        }
        .onReceive(
            NotificationCenter.default
                .publisher(for: Notification.Name.NSProcessInfoPowerStateDidChange)
                .receive(on: DispatchQueue.main)
        ) { _ in
            isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func interpolatedValues(at date: Date) -> SIMD3<Double> {
        let raw = min(1, max(0, date.timeIntervalSince(changedAt) / Self.transitionDuration))
        let eased = raw * raw * (3 - 2 * raw)
        return fromValues + (toValues - fromValues) * eased
    }
}
