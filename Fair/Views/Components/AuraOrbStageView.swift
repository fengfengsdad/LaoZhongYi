import SwiftUI

/// 首页气韵球的前景层：球体本身由背景 `AuraFieldView`（Metal）绘制，
/// 这里只负责占位（把球的位置告诉气韵场）、轻点交互、状态语与归因面板。
struct AuraOrbStageView: View {
    let vibe: AuraVibeSnapshot
    let fieldState: AuraFieldState
    var contentVisible: Bool = true
    @Binding var isExpanded: Bool

    @State private var showAttributionSpace: Bool = false
    @State private var showAttributionContent: Bool = false
    @State private var attributionTask: Task<Void, Never>?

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
                Button {
                    toggleAttribution()
                } label: {
                    (
                        Text(vibe.poeticStatusLine)
                            .font(.system(size: 19, weight: .medium, design: .serif))
                            .foregroundStyle(AuraTheme.primaryText)
                        + Text(" ")
                        + Text(Image(systemName: showAttributionSpace ? "chevron.up" : "chevron.down"))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.45))
                    )
                    .tracking(0.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .contentTransition(.opacity)
                }
                .buttonStyle(.plain)
                .accessibilityHint("轻点展开或收起此刻气韵归因")

                if let activeEvent = vibe.activeEventLabel {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(auraTint)
                            .frame(width: 5, height: 5)
                        Text(activeEvent)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(AuraTheme.secondaryText.opacity(0.78))
                    }
                    .transition(.opacity)
                }
            }
            .opacity(contentVisible ? 1 : 0)
            .offset(y: contentVisible ? 0 : 8)

            if showAttributionSpace {
                attributionPanel
                    .padding(.top, 8)
                    .opacity(contentVisible && showAttributionContent ? 1 : 0)
                    .scaleEffect(showAttributionContent ? 1.0 : 0.97, anchor: .top)
                    .transition(.identity)
            }
        }
        .padding(.bottom, 2)
        .onChange(of: isExpanded) { _, newValue in
            animateAttribution(to: newValue)
        }
        .onDisappear {
            attributionTask?.cancel()
        }
    }

    private func toggleAttribution() {
        HapticFeedback.impact(.light)
        fieldState.registerTap()
        isExpanded.toggle()
    }

    private func animateAttribution(to expanded: Bool) {
        attributionTask?.cancel()
        if expanded {
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.38)) {
                showAttributionSpace = true
            }
            attributionTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(130))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.34)) {
                    showAttributionContent = true
                }
            }
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                showAttributionContent = false
            }
            attributionTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(140))
                guard !Task.isCancelled else { return }
                withAnimation(.timingCurve(0.4, 0.0, 0.2, 1.0, duration: 0.32)) {
                    showAttributionSpace = false
                }
            }
        }
    }

    // MARK: - 东方云纸归因手札（去胶囊、去彩色圆标，全靠留白与字体层次）

    private var attributionPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 0) {
                axisColumn(
                    label: "寒热",
                    value: vibe.thermalStateWord,
                    isDeviated: abs(vibe.thermal) >= 0.28
                )
                verticalHairline
                axisColumn(
                    label: "通畅",
                    value: vibe.clarityStateWord,
                    isDeviated: vibe.clarity <= 0.48
                )
                verticalHairline
                axisColumn(
                    label: "气力",
                    value: vibe.vitalityStateWord,
                    isDeviated: vibe.vitality <= 0.48
                )
            }

            Rectangle()
                .fill(AuraTheme.primaryText.opacity(0.06))
                .frame(height: 0.5)

            if vibe.causalFactors.isEmpty {
                Text("天时、节律与你的底色都处在舒服区间，此刻气韵平和稳妥。")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuraTheme.secondaryText)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(vibe.causalFactors) { factor in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: factor.icon)
                                .font(.system(size: 12, weight: .light))
                                .foregroundStyle(AuraTheme.primaryText.opacity(0.46))
                                .frame(width: 16, alignment: .center)
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(factor.title)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(AuraTheme.primaryText.opacity(0.88))
                                Text(factor.impactNote)
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundStyle(AuraTheme.secondaryText)
                                    .lineSpacing(2)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .auraEditorialNote(cornerRadius: 22)
    }

    private var verticalHairline: some View {
        Rectangle()
            .fill(AuraTheme.primaryText.opacity(0.08))
            .frame(width: 0.5, height: 22)
    }

    private func axisColumn(label: String, value: String, isDeviated: Bool) -> some View {
        VStack(spacing: 5) {
            Text(label)
                .font(.system(size: 11, weight: .regular))
                .tracking(1.2)
                .foregroundStyle(AuraTheme.secondaryText.opacity(0.75))

            HStack(spacing: 5) {
                if isDeviated {
                    Circle()
                        .fill(auraTint)
                        .frame(width: 4.5, height: 4.5)
                }
                Text(value)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .foregroundStyle(AuraTheme.primaryText)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

extension View {
    /// 无边界「云纸悬浮」磨砂卡片：适用于建档卡片等需要较清晰衬底的场景。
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

    /// 极轻透「宣纸手札」表面：用于首页点击展开后的手札，让背后的晴空雾色温柔透纸呼吸。
    func auraEditorialNote(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(Color.white.opacity(0.36)))
                    .shadow(color: Color.black.opacity(0.04), radius: 22, x: 0, y: 10)
            }
    }
}

// MARK: - Preview

private struct AuraOrbPreviewHarness: View {
    let vibe: AuraVibeSnapshot
    @State private var fieldState = AuraFieldState()
    @State private var isExpanded = false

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
                    AuraOrbStageView(vibe: vibe, fieldState: fieldState, isExpanded: $isExpanded)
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
