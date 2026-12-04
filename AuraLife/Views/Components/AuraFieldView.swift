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

    @ObservationIgnored private var restCenterY: CGFloat?

    func updateOrbFrame(_ frame: CGRect) {
        guard frame.width > 0, frame.height > 0 else { return }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        if restCenterY == nil { restCenterY = center.y }
        let rest = restCenterY ?? center.y
        let radius = min(frame.width, frame.height) * 0.32
        orbCenter = center
        orbRadius = radius
        settle = min(1, max(0, (rest - center.y) / max(rest + radius, 1)))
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
    /// 与 AuraField.metal 中平和天幕基色一致的深暗岩底色。
    static let inkBackground = Color(red: 0.095, green: 0.092, blue: 0.088)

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

/// 全屏气韵场：通透黑玻璃球 + 持续流动的气韵烟（Metal shader）。
struct AuraFieldView: View {
    let thermal: Double
    let clarity: Double
    let vitality: Double
    let state: AuraFieldState
    var neutralPreset: AuraNeutralPalettePreset = .moonPearl

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var isVisible = true
    @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var fromValues = SIMD3<Double>(0, 0.7, 0.72)
    @State private var toValues = SIMD3<Double>(0, 0.7, 0.72)
    @State private var changedAt = Date.distantPast
    @State private var hasSeeded = false

    private static let transitionDuration: TimeInterval = 1.2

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
                let time = Float(now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
                let tapAge = Float(min(10, max(0, now.timeIntervalSince(state.tapDate))))

                Rectangle()
                    .fill(Color.black)
                    .colorEffect(
                        ShaderLibrary.auraField(
                            .float2(geo.size),
                            .float(time),
                            .float(Float(values.x)),
                            .float(Float(values.y)),
                            .float(Float(values.z)),
                            .float2(center),
                            .float(Float(state.orbRadius)),
                            .float(Float(state.settle)),
                            .float(tapAge),
                            .float(Float(neutralPreset.rawValue))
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
