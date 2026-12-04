#if DEBUG
import SwiftUI

/// 气韵球视觉调试台（仅 DEBUG 编译）：打开本文件 Xcode Canvas 即可实时切换配色、状态、三轴滑块与上滑收拢效果。
struct AuraOrbPaletteGalleryView: View {
    private enum StatePreset: String, CaseIterable, Identifiable {
        case sereneFull = "平和 · 清透 · 饱满"
        case sereneHeavy = "平和 · 发沉 · 蓄能"
        case coldHeavy = "偏寒 · 发沉 · 蓄能"
        case warmFull = "偏热 · 清透 · 饱满"

        var id: String { rawValue }

        var values: (thermal: Double, clarity: Double, vitality: Double) {
            switch self {
            case .sereneFull: return (0.0, 0.90, 0.88)
            case .sereneHeavy: return (0.0, 0.18, 0.34)
            case .coldHeavy: return (-0.75, 0.18, 0.32)
            case .warmFull: return (0.80, 0.78, 0.90)
            }
        }

        var poeticLine: String {
            switch self {
            case .sereneFull: return "气韵清透饱满，今天很有底气"
            case .sereneHeavy: return "空气偏闷加上久坐，气韵有点往下沉"
            case .coldHeavy: return "天色偏凉气压低，宜喝口温热的"
            case .warmFull: return "体表与环境偏暖散，选清爽温润口最舒服"
            }
        }
    }

    @State private var selectedPalette: AuraNeutralPalettePreset = .moonPearl
    @State private var selectedState: StatePreset = .sereneFull
    @State private var thermal: Double = 0.0
    @State private var clarity: Double = 0.90
    @State private var vitality: Double = 0.88
    @State private var simulatedScrollOffset: Double = 0.0
    @State private var showSliders: Bool = false
    @State private var hideControls: Bool = false
    @State private var fieldState = AuraFieldState()

    var body: some View {
        ZStack {
            AuraFieldPalette.inkBackground.ignoresSafeArea()

            AuraFieldView(
                thermal: thermal,
                clarity: clarity,
                vitality: vitality,
                state: fieldState,
                neutralPreset: selectedPalette
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    if !hideControls {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedPalette.shortName)
                                .font(.system(.headline, design: .serif))
                                .foregroundStyle(.white)
                            Text(selectedPalette.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.68))
                        }
                    }
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            hideControls.toggle()
                        }
                    } label: {
                        Label(hideControls ? "显示调试台" : "纯净查看", systemImage: hideControls ? "slider.horizontal.3" : "eye")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer(minLength: 8)

                // 球体定位与轻点涟漪区域（支持用滑块模拟上滑联动）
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
                    .foregroundStyle(.white.opacity(0.94))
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
        .environment(\.colorScheme, .dark)
    }

    private var controlPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                Text("平和配色方案")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AuraNeutralPalettePreset.allCases) { preset in
                            let isSelected = preset == selectedPalette
                            Button {
                                HapticFeedback.impact(.light)
                                selectedPalette = preset
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(preset.swatchColor)
                                        .frame(width: 10, height: 10)
                                        .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.6))
                                    Text(preset.shortName)
                                        .font(.caption.weight(isSelected ? .semibold : .medium))
                                        .foregroundStyle(isSelected ? .white : .white.opacity(0.75))
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(
                                    isSelected ? Color.white.opacity(0.18) : Color.white.opacity(0.06),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? preset.swatchColor.opacity(0.85) : Color.white.opacity(0.10), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("状态切换")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showSliders.toggle()
                        }
                    } label: {
                        Text(showSliders ? "收起微调" : "手动微调三轴 / 上滑")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(selectedPalette.swatchColor)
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
                                    .foregroundStyle(isSelected ? .white : .white.opacity(0.72))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        isSelected ? Color.white.opacity(0.16) : Color.white.opacity(0.05),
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
        .auraFrostedCard(cornerRadius: 22)
    }

    private func sliderRow(label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 72, alignment: .leading)
            Slider(value: value, in: range)
                .tint(selectedPalette.swatchColor)
            Text(String(format: "%.2f", value.wrappedValue))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 36, alignment: .trailing)
        }
    }
}

#Preview("气韵球调试台") {
    AuraOrbPaletteGalleryView()
}
#endif
