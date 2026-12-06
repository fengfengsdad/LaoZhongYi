#if DEBUG
import SwiftUI

/// 气韵视觉调试台（仅 DEBUG 编译）：默认展示「方案 C · 晴空昼光无边界漫散柔光雾」（含暮山蓝紫偏寒与江南烟雨发沉），支持一键对比旧版黑玻璃。
struct AuraOrbPaletteGalleryView: View {
    private enum VisualMode: String, CaseIterable, Identifiable {
        case diffusedSky = "方案 C · 晴空光雾"
        case darkCrystal = "对比 · 深色黑玻璃"

        var id: String { rawValue }
    }

    private enum StatePreset: String, CaseIterable, Identifiable {
        case sereneFull = "平和 · 清透 · 饱满"
        case sereneHeavy = "平和 · 发沉 · 蓄能"
        case coldClear = "偏寒 · 清透 · 饱满"
        case coldHeavy = "偏寒 · 发沉 · 蓄能"
        case warmFull = "偏热 · 清透 · 饱满"
        case warmHeavy = "偏热 · 发沉 · 平稳"

        var id: String { rawValue }

        var values: (thermal: Double, clarity: Double, vitality: Double) {
            switch self {
            case .sereneFull: return (0.0, 0.90, 0.88)
            case .sereneHeavy: return (0.0, 0.16, 0.34)
            case .coldClear: return (-0.75, 0.88, 0.82)
            case .coldHeavy: return (-0.75, 0.18, 0.32)
            case .warmFull: return (0.80, 0.85, 0.90)
            case .warmHeavy: return (0.75, 0.22, 0.52)
            }
        }

        var poeticLine: String {
            switch self {
            case .sereneFull: return "气韵清透饱满，今天很有底气"
            case .sereneHeavy: return "空气偏闷加上久坐，气韵有点往下沉"
            case .coldClear: return "暮山微凉天色静，喝口温热的正好"
            case .coldHeavy: return "天色偏凉气压低，宜喝口温热的慢慢蓄能"
            case .warmFull: return "体表与环境偏暖散，选清爽温润口最舒服"
            case .warmHeavy: return "偏暖又有些闷滞，泡杯清顺热茶散一散"
            }
        }
    }

    @State private var visualMode: VisualMode = .diffusedSky
    @State private var selectedCoreStyle: AuraDiffusedCoreStyle = .morningAmber
    @State private var selectedDarkPalette: AuraNeutralPalettePreset = .moonPearl
    @State private var selectedState: StatePreset = .sereneFull
    @State private var thermal: Double = 0.0
    @State private var clarity: Double = 0.90
    @State private var vitality: Double = 0.88
    @State private var simulatedScrollOffset: Double = 0.0
    @State private var showSliders: Bool = false
    @State private var hideControls: Bool = false
    @State private var fieldState = AuraFieldState()

    private var isLightUI: Bool { visualMode == .diffusedSky }
    private var fgPrimary: Color { isLightUI ? Color(red: 0.17, green: 0.19, blue: 0.20) : .white }
    private var fgSecondary: Color { isLightUI ? Color(red: 0.36, green: 0.40, blue: 0.42) : .white.opacity(0.68) }

    var body: some View {
        ZStack {
            if visualMode == .diffusedSky {
                Color(red: 0.972, green: 0.955, blue: 0.918).ignoresSafeArea()
                AuraDiffusedMistView(
                    thermal: thermal,
                    clarity: clarity,
                    vitality: vitality,
                    state: fieldState,
                    coreStyle: selectedCoreStyle
                )
                .ignoresSafeArea()
            } else {
                AuraFieldPalette.inkBackground.ignoresSafeArea()
                AuraFieldView(
                    thermal: thermal,
                    clarity: clarity,
                    vitality: vitality,
                    state: fieldState,
                    neutralPreset: selectedDarkPalette,
                    isLightBackdrop: false
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    if !hideControls {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(visualMode == .diffusedSky ? "晴空光雾 · \(selectedCoreStyle.shortName)" : "黑玻璃 · \(selectedDarkPalette.shortName)")
                                .font(.system(.headline, design: .serif))
                                .foregroundStyle(fgPrimary)
                            Text(visualMode == .diffusedSky ? selectedCoreStyle.subtitle : selectedDarkPalette.subtitle)
                                .font(.caption2)
                                .foregroundStyle(fgSecondary)
                        }
                    }
                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            visualMode = (visualMode == .diffusedSky) ? .darkCrystal : .diffusedSky
                        }
                    } label: {
                        Label(visualMode == .diffusedSky ? "看黑玻璃" : "看晴空光雾", systemImage: visualMode == .diffusedSky ? "moon.fill" : "sun.max.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(fgPrimary.opacity(0.9))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(fgPrimary.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            hideControls.toggle()
                        }
                    } label: {
                        Label(hideControls ? "调试" : "纯净", systemImage: hideControls ? "slider.horizontal.3" : "eye")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(fgPrimary.opacity(0.9))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(fgPrimary.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer(minLength: 8)

                // 气韵中心定位与轻点漫散光波区域（支持模拟上滑）
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 290)
                    .offset(y: -simulatedScrollOffset * 360.0)
                    .contentShape(Rectangle())
                    .background(
                        GeometryReader { proxy in
                            let frame = proxy.frame(in: .global)
                            Color.clear
                                .onAppear { fieldState.updateOrbFrame(frame) }
                                .onChange(of: frame) { _, newFrame in fieldState.updateOrbFrame(newFrame) }
                        }
                    )
                    .onTapGesture {
                        HapticFeedback.impact(.light)
                        fieldState.registerTap()
                    }

                Text(selectedState.poeticLine)
                    .font(.system(size: 19, weight: .medium, design: .serif))
                    .foregroundStyle(fgPrimary.opacity(0.92))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 4)
                    .opacity(1.0 - min(1.0, simulatedScrollOffset * 1.4))

                Spacer(minLength: 16)

                if !hideControls {
                    controlPanel
                        .padding(.horizontal, 14)
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .environment(\.colorScheme, isLightUI ? .light : .dark)
    }

    private var controlPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if visualMode == .diffusedSky {
                VStack(alignment: .leading, spacing: 7) {
                    Text("平和柔光核色调（方案 C）")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(fgSecondary)

                    HStack(spacing: 8) {
                        ForEach(AuraDiffusedCoreStyle.allCases) { style in
                            let isSelected = style == selectedCoreStyle
                            Button {
                                HapticFeedback.impact(.light)
                                selectedCoreStyle = style
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(style.swatchColor)
                                        .frame(width: 11, height: 11)
                                        .overlay(Circle().stroke(fgPrimary.opacity(0.25), lineWidth: 0.7))
                                    Text(style.shortName)
                                        .font(.caption.weight(isSelected ? .semibold : .medium))
                                        .foregroundStyle(isSelected ? fgPrimary : fgPrimary.opacity(0.72))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? fgPrimary.opacity(0.11) : fgPrimary.opacity(0.04),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? fgPrimary.opacity(0.26) : fgPrimary.opacity(0.08), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    Text("黑玻璃平和配色")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(fgSecondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(AuraNeutralPalettePreset.allCases) { preset in
                                let isSelected = preset == selectedDarkPalette
                                Button {
                                    HapticFeedback.impact(.light)
                                    selectedDarkPalette = preset
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(preset.swatchColor)
                                            .frame(width: 10, height: 10)
                                        Text(preset.shortName)
                                            .font(.caption.weight(isSelected ? .semibold : .medium))
                                            .foregroundStyle(isSelected ? fgPrimary : fgPrimary.opacity(0.72))
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 8)
                                    .background(
                                        isSelected ? fgPrimary.opacity(0.16) : fgPrimary.opacity(0.05),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("状态切换")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(fgSecondary)
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showSliders.toggle()
                        }
                    } label: {
                        Text(showSliders ? "收起微调" : "手动微调三轴 / 上滑")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(isLightUI ? AuraTheme.sageGreen : selectedDarkPalette.swatchColor)
                    }
                    .buttonStyle(.plain)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(StatePreset.allCases) { state in
                            let isSelected = state == selectedState
                            Button {
                                HapticFeedback.impact(.light)
                                selectedState = state
                                thermal = state.values.thermal
                                clarity = state.values.clarity
                                vitality = state.values.vitality
                            } label: {
                                Text(state.rawValue)
                                    .font(.caption2.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? fgPrimary : fgPrimary.opacity(0.72))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        isSelected ? fgPrimary.opacity(0.13) : fgPrimary.opacity(0.05),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if showSliders {
                VStack(spacing: 6) {
                    sliderRow(label: "寒 ↔ 热", value: $thermal, range: -1.0...1.0)
                    sliderRow(label: "发沉 ↔ 清透", value: $clarity, range: 0.0...1.0)
                    sliderRow(label: "蓄能 ↔ 饱满", value: $vitality, range: 0.0...1.0)
                    sliderRow(label: "模拟上滑", value: $simulatedScrollOffset, range: 0.0...1.0)
                }
                .padding(.top, 2)
                .transition(.opacity)
            }
        }
        .padding(14)
        .background {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(isLightUI ? Color.white.opacity(0.45) : AuraTheme.cardSurface.opacity(0.55)))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(fgPrimary.opacity(isLightUI ? 0.10 : 0.12), lineWidth: 1)
        )
    }

    private func sliderRow(label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(fgPrimary.opacity(0.78))
                .frame(width: 72, alignment: .leading)
            Slider(value: value, in: range)
                .tint(isLightUI ? AuraTheme.sageGreen : selectedDarkPalette.swatchColor)
            Text(String(format: "%.2f", value.wrappedValue))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(fgSecondary)
                .frame(width: 36, alignment: .trailing)
        }
    }
}

#Preview("气韵调试台 · 方案 C 晴空光雾") {
    AuraOrbPaletteGalleryView()
}
#endif
