import SwiftUI

/// 首页气韵球的前景层：球体本身由背景 `AuraFieldView`（Metal）绘制，
/// 这里只负责占位（把球的位置告诉气韵场）、轻点交互、状态语与归因面板。
struct AuraOrbStageView: View {
    let vibe: AuraVibeSnapshot
    let fieldState: AuraFieldState
    var contentVisible: Bool = true

    @State private var showAttribution: Bool = false

    private var auraTint: Color {
        AuraFieldPalette.daylightAccentColor(thermal: vibe.thermal)
    }

    var body: some View {
        VStack(spacing: 12) {
            // 球的占位区：透明，位置实时同步给背景气韵场
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .contentShape(Rectangle())
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .global)
                } action: { frame in
                    fieldState.updateOrbFrame(frame)
                }
                .onTapGesture {
                    toggleAttribution()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("气韵球：\(vibe.poeticStatusLine)")
                .accessibilityHint("轻点展开或收起此刻气韵归因")
                .accessibilityAddTraits(.isButton)

            VStack(spacing: 6) {
                Text(vibe.poeticStatusLine)
                    .font(.system(size: 19, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 18)
                    .contentTransition(.opacity)

                Button {
                    toggleAttribution()
                } label: {
                    HStack(spacing: 5) {
                        if let activeEvent = vibe.activeEventLabel {
                            Circle()
                                .fill(auraTint)
                                .frame(width: 5, height: 5)
                            Text(activeEvent)
                                .foregroundStyle(AuraTheme.secondaryText)
                            Text("·")
                                .foregroundStyle(AuraTheme.secondaryText.opacity(0.5))
                        }
                        Text(showAttribution ? "收起" : "轻点气韵看原因")
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.82))
                        Image(systemName: showAttribution ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.65))
                    }
                    .font(.caption2.weight(.medium))
                }
                .buttonStyle(.plain)
            }
            .opacity(contentVisible ? 1 : 0)
            .offset(y: contentVisible ? 0 : 8)

            if showAttribution {
                attributionPanel
                    .padding(.top, 4)
                    .opacity(contentVisible ? 1 : 0)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.bottom, 6)
    }

    private func toggleAttribution() {
        HapticFeedback.impact(.light)
        fieldState.registerTap()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
            showAttribution.toggle()
        }
    }

    // MARK: - 此刻为何如此（只讲白话归因，不堆进度条与分数）

    private var attributionPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                stateWordPill(dimension: "寒热", value: vibe.thermalStateWord, tint: auraTint)
                stateWordPill(dimension: "通畅", value: vibe.clarityStateWord, tint: vibe.clarity <= 0.45 ? AuraTheme.inkSlate : AuraTheme.sageGreen)
                stateWordPill(dimension: "气力", value: vibe.vitalityStateWord, tint: vibe.vitality <= 0.45 ? AuraTheme.inkSlate : AuraTheme.warmGinger)
            }

            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            if vibe.causalFactors.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "leaf")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.sageGreen)
                    Text("天气、节律与你的底色都处在舒服区间，此刻气韵平和稳妥。")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.secondaryText)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(vibe.causalFactors) { factor in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: factor.icon)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(tint(for: factor.dimension))
                                .frame(width: 22, height: 22)
                                .background(tint(for: factor.dimension).opacity(0.14), in: Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(factor.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuraTheme.primaryText)
                                Text(factor.impactNote)
                                    .font(.caption2)
                                    .foregroundStyle(AuraTheme.secondaryText)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .padding(14)
        .auraFrostedCard(cornerRadius: 20)
    }

    private func stateWordPill(dimension: String, value: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
            Text(dimension)
                .font(.caption2)
                .foregroundStyle(AuraTheme.secondaryText)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AuraTheme.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.55), in: Capsule())
    }

    private func tint(for dimension: AuraDimension) -> Color {
        switch dimension {
        case .thermal: return auraTint
        case .clarity: return AuraTheme.inkSlate
        case .vitality: return AuraTheme.sageGreen
        }
    }
}

extension View {
    /// 无边界「云纸悬浮」磨砂卡片：背景晴空云雾流过卡片后方时会被柔化，去掉硬边框改用柔光与微影浮于雾上。
    func auraFrostedCard(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(Color.white.opacity(0.50)))
                    .shadow(color: Color.black.opacity(0.045), radius: 18, x: 0, y: 8)
            }
    }
}

// MARK: - Preview

private struct AuraOrbPreviewHarness: View {
    let vibe: AuraVibeSnapshot
    @State private var fieldState = AuraFieldState()

    var body: some View {
        ZStack {
            AuraFieldPalette.daylightBackground.ignoresSafeArea()
            AuraDiffusedMistView(
                thermal: vibe.thermal,
                clarity: vibe.clarity,
                vitality: vibe.vitality,
                state: fieldState
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    AuraOrbStageView(vibe: vibe, fieldState: fieldState)
                    ForEach(0..<3) { _ in
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(.clear)
                            .frame(height: 180)
                            .auraFrostedCard(cornerRadius: 22)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 20)
            }
        }
        .environment(\.colorScheme, .light)
    }
}

private extension AuraVibeSnapshot {
    static func preview(
        line: String,
        thermal: Double,
        clarity: Double,
        vitality: Double,
        factors: [AuraCausalFactor] = []
    ) -> AuraVibeSnapshot {
        AuraVibeSnapshot(
            tone: .sereneClear,
            poeticStatusLine: line,
            headline: line,
            allowance: .greenLight,
            thermal: thermal,
            clarity: clarity,
            vitality: vitality,
            causalFactors: factors,
            ambientHint: "",
            activeEventLabel: nil,
            hasRecentConsumeRipple: false,
            hasRecentRestoreRipple: false
        )
    }
}

#Preview("平和 · 清透 · 饱满") {
    AuraOrbPreviewHarness(vibe: .preview(
        line: "气韵清透饱满，今天很有底气",
        thermal: 0.0, clarity: 0.9, vitality: 0.85,
        factors: [
            AuraCausalFactor(id: "1", dimension: .clarity, icon: "sun.horizon", title: "天朗气清 · 湿度 44%", impactNote: "外界干爽，助气韵清透", magnitude: 0.3)
        ]
    ))
}

#Preview("偏热 · 饱满") {
    AuraOrbPreviewHarness(vibe: .preview(
        line: "体表与环境偏暖散，选清爽温润口最舒服",
        thermal: 0.8, clarity: 0.7, vitality: 0.9
    ))
}

#Preview("偏寒 · 发沉 · 蓄能") {
    AuraOrbPreviewHarness(vibe: .preview(
        line: "气压偏低加上久坐，气韵有点往下沉",
        thermal: -0.6, clarity: 0.15, vitality: 0.3
    ))
}
